import '../../core/utils/recipe_sanitizer.dart';

enum ExpiryStatus { fresh, expiringSoon, expired, unknown }

/// Shared ingredient-name matching for pantry recommendations and consumption.
/// Ignores preparation adjectives and normalises common ingredient synonyms.
class IngredientNameMatcher {
  static String key(String value) {
    var text = value
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    const removable = {
      'fresh', 'frozen', 'dried', 'cooked', 'uncooked', 'raw', 'ripe',
      'chopped', 'diced', 'minced', 'sliced', 'grated', 'crushed',
      'ground', 'peeled', 'seeded', 'boneless', 'skinless', 'large',
      'small', 'medium', 'whole', 'organic', 'optional',
    };
    var words = text.split(' ').where((word) => word.isNotEmpty && !removable.contains(word)).toList();
    text = words.join(' ');
    if (text.isEmpty) return '';
    const aliases = {
      'raspberries': 'raspberry',
      'strawberries': 'strawberry',
      'blueberries': 'blueberry',
      'blackberries': 'blackberry',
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
    if (aliases.containsKey(text)) return aliases[text]!;
    words = text.split(' ').map((word) {
      if (word.endsWith('ies') && word.length > 4) {
        return '${word.substring(0, word.length - 3)}y';
      }
      if ((word.endsWith('oes') || word.endsWith('ches') ||
              word.endsWith('shes') || word.endsWith('xes') ||
              word.endsWith('zes')) &&
          word.length > 4) {
        return word.substring(0, word.length - 2);
      }
      if (word.endsWith('s') && !word.endsWith('ss') &&
          !word.endsWith('us') && !word.endsWith('is') && word.length > 3) {
        return word.substring(0, word.length - 1);
      }
      return word;
    }).toList();
    text = words.join(' ');
    return aliases[text] ?? text;
  }

  static bool matches(String first, String second) {
    final a = key(first);
    final b = key(second);
    if (a.isEmpty || b.isEmpty) return false;
    if (a == b) return true;
    final aWords = a.split(' ').toSet();
    final bWords = b.split(' ').toSet();
    final smaller = aWords.length <= bWords.length ? aWords : bWords;
    final larger = identical(smaller, aWords) ? bWords : aWords;
    const generic = {'oil', 'sauce', 'water', 'juice', 'stock', 'powder', 'salt', 'sugar'};
    return smaller.length < larger.length &&
        smaller.every((word) => word.length >= 4 && !generic.contains(word) && larger.contains(word));
  }
}

/// A visible ingredient detected in a pantry photo, including cautious
/// quantity and unit estimates when the image provides enough evidence.
class RecognizedPantryIngredient {
  const RecognizedPantryIngredient({
    required this.name,
    this.estimatedQuantity,
    this.unit,
    this.category,
    this.packageInfo,
  });

  final String name;
  final double? estimatedQuantity;
  final String? unit;
  final String? category;
  final String? packageInfo;
}

double _double(dynamic value) {
  if (value == null) return 0;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString()) ?? 0;
}

int _int(dynamic value, {int defaultValue = 0}) {
  if (value == null) return defaultValue;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString()) ?? defaultValue;
}

bool _bool(dynamic value, {bool defaultValue = false}) {
  if (value == null) return defaultValue;
  if (value is bool) return value;
  if (value is num) return value != 0;
  final str = value.toString().toLowerCase();
  if (str == 'true' || str == '1') return true;
  if (str == 'false' || str == '0') return false;
  return defaultValue;
}

String _string(dynamic value, {String defaultValue = ''}) {
  if (value == null) return defaultValue;
  final str = value.toString().trim();
  return str.isEmpty ? defaultValue : str;
}

DateTime? _date(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  return DateTime.tryParse(value.toString());
}

class Profile {
  const Profile({
    required this.id,
    this.displayName = '',
    this.avatarUrl,
    this.favoriteFoods = const [],
    this.dislikedFoods = const [],
    this.allergies = const [],
    this.dietaryRestrictions = const [],
    this.dietaryLifestyle = 'omnivore',
    this.preferredCuisines = const [],
    this.preferredMealTypes = const [],
    this.goals = const [],
    this.healthGoal = 'maintenance',
    this.spiceLevel = 'medium',
    this.oilLevel = 'medium',
    this.saltLevel = 'medium',
    this.expiryWarningDays = 3,
    this.notificationEnabled = true,
    this.dailyMealReminders = true,
    this.healthConnectEnabled = false,
    this.maxPrepTime = 60,
    this.servingPreference = 2,
    this.preferences = const {},
  });

  final String id;
  final String displayName;
  final String? avatarUrl;
  final List<String> favoriteFoods;
  final List<String> dislikedFoods;
  final List<String> allergies;
  final List<String> dietaryRestrictions;
  final String dietaryLifestyle;
  final List<String> preferredCuisines;
  final List<String> preferredMealTypes;
  final List<String> goals;
  final String healthGoal;
  final String spiceLevel;
  final String oilLevel;
  final String saltLevel;
  final int expiryWarningDays;
  final bool notificationEnabled;
  final bool dailyMealReminders;
  final bool healthConnectEnabled;
  final int maxPrepTime;
  final int servingPreference;
  final Map<String, dynamic> preferences;

  bool get onboardingCompleted =>
      (preferences['onboarding_completed'] ?? false) as bool;

  factory Profile.fromJson(Map<String, dynamic> json) {
    final rawPreferences = json['preferences'];
    final preferences = rawPreferences is Map
        ? Map<String, dynamic>.from(rawPreferences)
        : <String, dynamic>{};
    // Retain an explicit nested value if the two stored flags disagree.
    // This prevents an incomplete profile marked false in preferences from
    // being treated as complete solely because the top-level column is true.
    if (json['onboarding_completed'] != null) {
      preferences.putIfAbsent(
        'onboarding_completed',
        () => json['onboarding_completed'],
      );
    }
    return Profile(
      id: _string(json['id']),
      displayName: _string(json['display_name'] ?? json['username']),
      avatarUrl: json['avatar_url'] != null ? _string(json['avatar_url']) : null,
      favoriteFoods: List<String>.from(json['favorite_foods'] ?? const []),
      dislikedFoods: List<String>.from(json['disliked_foods'] ?? const []),
      allergies: List<String>.from(json['allergies'] ?? const []),
      dietaryRestrictions: List<String>.from(
        json['dietary_restrictions'] ?? const [],
      ),
      dietaryLifestyle: _string(json['dietary_lifestyle'], defaultValue: 'omnivore'),
      preferredCuisines: List<String>.from(
        json['preferred_cuisines'] ?? const [],
      ),
      preferredMealTypes: List<String>.from(
        json['preferred_meal_types'] ?? const [],
      ),
      goals: List<String>.from(preferences['goals'] ?? const []),
      healthGoal: _string(json['health_goal'], defaultValue: 'maintenance'),
      spiceLevel: _string(json['spice_level'], defaultValue: 'medium'),
      oilLevel: _string(json['oil_level'], defaultValue: 'medium'),
      saltLevel: _string(json['salt_level'], defaultValue: 'medium'),
      expiryWarningDays: _int(json['expiry_warning_days'], defaultValue: 3),
      notificationEnabled: _bool(json['notification_enabled'], defaultValue: true),
      dailyMealReminders: _bool(preferences['daily_meal_reminders'], defaultValue: true),
      healthConnectEnabled: _bool(json['health_connect_enabled']),
      maxPrepTime: _int(json['max_prep_time'], defaultValue: 60),
      servingPreference: switch (
          (json['serving_preference'] ?? '2').toString()) {
        '0' => 0,
        '1' => 1,
        '2' => 2,
        '3-4' => 4,
        '5+' => 6,
        _ => 2,
      },
      preferences: preferences,
    );
  }

  Profile copyWith({
    String? displayName,
    String? avatarUrl,
    List<String>? favoriteFoods,
    List<String>? dislikedFoods,
    List<String>? allergies,
    List<String>? dietaryRestrictions,
    String? dietaryLifestyle,
    List<String>? preferredCuisines,
    List<String>? preferredMealTypes,
    List<String>? goals,
    String? healthGoal,
    String? spiceLevel,
    String? oilLevel,
    String? saltLevel,
    int? expiryWarningDays,
    bool? notificationEnabled,
    bool? dailyMealReminders,
    bool? healthConnectEnabled,
    int? maxPrepTime,
    int? servingPreference,
    Map<String, dynamic>? preferences,
  }) =>
      Profile(
        id: id,
        displayName: displayName ?? this.displayName,
        avatarUrl: avatarUrl ?? this.avatarUrl,
        favoriteFoods: favoriteFoods ?? this.favoriteFoods,
        dislikedFoods: dislikedFoods ?? this.dislikedFoods,
        allergies: allergies ?? this.allergies,
        dietaryRestrictions: dietaryRestrictions ?? this.dietaryRestrictions,
        dietaryLifestyle: dietaryLifestyle ?? this.dietaryLifestyle,
        preferredCuisines: preferredCuisines ?? this.preferredCuisines,
        preferredMealTypes: preferredMealTypes ?? this.preferredMealTypes,
        goals: goals ?? this.goals,
        healthGoal: healthGoal ?? this.healthGoal,
        spiceLevel: spiceLevel ?? this.spiceLevel,
        oilLevel: oilLevel ?? this.oilLevel,
        saltLevel: saltLevel ?? this.saltLevel,
        expiryWarningDays: expiryWarningDays ?? this.expiryWarningDays,
        notificationEnabled: notificationEnabled ?? this.notificationEnabled,
        dailyMealReminders: dailyMealReminders ?? this.dailyMealReminders,
        healthConnectEnabled: healthConnectEnabled ?? this.healthConnectEnabled,
        maxPrepTime: maxPrepTime ?? this.maxPrepTime,
        servingPreference: servingPreference ?? this.servingPreference,
        preferences: preferences ?? this.preferences,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'display_name': displayName,
        'avatar_url': avatarUrl,
        'favorite_foods': favoriteFoods,
        'disliked_foods': dislikedFoods,
        'allergies': allergies,
        'dietary_restrictions': dietaryRestrictions,
        'dietary_lifestyle': dietaryLifestyle.trim().isEmpty ? 'omnivore' : dietaryLifestyle,
        'preferred_cuisines': preferredCuisines,
        'preferred_meal_types': preferredMealTypes,
        'health_goal': healthGoal.trim().isEmpty ? 'maintenance' : healthGoal,
        'spice_level': spiceLevel.trim().isEmpty ? 'medium' : spiceLevel,
        'oil_level': oilLevel.trim().isEmpty ? 'medium' : oilLevel,
        'salt_level': saltLevel.trim().isEmpty ? 'medium' : saltLevel,
        'expiry_warning_days': expiryWarningDays,
        'notification_enabled': notificationEnabled,
        'health_connect_enabled': healthConnectEnabled,
        'max_prep_time': maxPrepTime,
        'serving_preference': servingPreference <= 0
            ? '0'
            : servingPreference == 1
                ? '1'
                : servingPreference == 2
                ? '2'
                : servingPreference <= 4
                    ? '3-4'
                    : '5+',
        'preferences': {
          ...preferences,
          'goals': goals,
          'daily_meal_reminders': dailyMealReminders,
        },
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };
}

class PantryItem {
  const PantryItem({
    required this.id,
    required this.name,
    required this.quantity,
    required this.unit,
    this.userId,
    this.pantryId,
    this.ingredientId,
    this.purchaseDate,
    this.expiryDate,
    this.category = 'other',
    this.brand,
    this.remark,
    this.lowStockThreshold = 0,
    this.source = 'manual',
    this.expiryStatus = ExpiryStatus.unknown,
    this.isLowStock = false,
  });

  final String id;
  final String? userId;
  final String? pantryId;
  final String? ingredientId;
  final String name;
  final double quantity;
  final String unit;
  final DateTime? purchaseDate;
  final DateTime? expiryDate;
  final String category;
  final String? brand;
  final String? remark;
  final double lowStockThreshold;
  final String source;
  final ExpiryStatus expiryStatus;
  final bool isLowStock;

  factory PantryItem.fromJson(Map<String, dynamic> json) {
    final rawStatus = (json['expiry_status'] ?? 'unknown').toString();
    return PantryItem(
      id: _string(json['id']),
      userId: json['user_id'] != null ? _string(json['user_id']) : null,
      pantryId: json['pantry_id'] != null ? _string(json['pantry_id']) : null,
      ingredientId: json['ingredient_id'] != null ? _string(json['ingredient_id']) : null,
      name: _string(json['name']),
      quantity: _double(json['quantity']),
      unit: _string(json['unit']),
      purchaseDate: _date(json['purchased_at'] ?? json['purchase_date']),
      expiryDate: _date(json['expires_at'] ?? json['expiry_date']),
      category: json['category'] != null ? _string(json['category']) : 'other',
      brand: json['brand'] != null ? _string(json['brand']) : null,
      remark: json['remark'] != null ? _string(json['remark']) : null,
      lowStockThreshold: _double(json['low_stock_threshold']),
      source: json['source'] != null ? _string(json['source']) : 'manual',
      expiryStatus: switch (rawStatus) {
        'fresh' => ExpiryStatus.fresh,
        'expiring_soon' => ExpiryStatus.expiringSoon,
        'expired' => ExpiryStatus.expired,
        _ => ExpiryStatus.unknown,
      },
      isLowStock: _bool(json['is_low_stock']),
    );
  }

  Map<String, dynamic> toMutation(String userId, String pantryId) => {
        'user_id': userId,
        'pantry_id': pantryId,
        'ingredient_id': ingredientId,
        'name': name.trim(),
        'quantity': quantity,
        'unit': unit.trim(),
        'purchase_date': purchaseDate?.toIso8601String().split('T').first,
        'purchased_at': purchaseDate?.toUtc().toIso8601String(),
        'expiry_date': expiryDate?.toIso8601String().split('T').first,
        'expires_at': expiryDate?.toUtc().toIso8601String(),
        'category': category,
        'brand': brand?.trim().isEmpty == true ? null : brand?.trim(),
        'remark': remark?.trim().isEmpty == true ? null : remark?.trim(),
        'low_stock_threshold': lowStockThreshold,
        'source': source,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };
}

class ShoppingItem {
  const ShoppingItem({
    required this.id,
    required this.name,
    required this.quantity,
    required this.unit,
    this.isPurchased = false,
    this.recipeId,
    this.source = 'manual',
    this.recipeTitle,
    this.purchasedAt,
  });

  final String id;
  final String name;
  final double quantity;
  final String unit;
  final bool isPurchased;
  final String? recipeId;
  final String source;
  final String? recipeTitle;
  final DateTime? purchasedAt;

  factory ShoppingItem.fromJson(Map<String, dynamic> json) {
    final relation = json['recipes'];
    final recipe = relation is Map
        ? Map<String, dynamic>.from(relation)
        : relation is List && relation.isNotEmpty && relation.first is Map
            ? Map<String, dynamic>.from(relation.first as Map)
            : null;
    return ShoppingItem(
      id: (json['id'] ?? '').toString(),
      name: (json['item_name'] ?? json['name'] ?? 'Shopping item').toString(),
      quantity: _double(json['quantity']),
      unit: (json['unit'] ?? '').toString(),
      isPurchased: json['is_purchased'] == true,
      recipeId: json['recipe_id']?.toString(),
      source: (json['source'] ?? 'manual').toString(),
      recipeTitle: recipe?['title']?.toString(),
      purchasedAt: _date(json['purchased_at']),
    );
  }
}

class CookingHistoryEntry {
  const CookingHistoryEntry({
    required this.id,
    required this.recipeId,
    required this.recipeTitle,
    required this.selectedServings,
    required this.status,
    required this.confirmedAt,
    this.recipeImageUrl,
    this.deductionApplied = false,
  });

  final String id;
  final String recipeId;
  final String recipeTitle;
  final String? recipeImageUrl;
  final double selectedServings;
  final String status;
  final DateTime confirmedAt;
  final bool deductionApplied;

  factory CookingHistoryEntry.fromJson(Map<String, dynamic> json) {
    final recipe = json['recipes'] as Map<String, dynamic>?;
    return CookingHistoryEntry(
      id: json['id'] as String,
      recipeId: (json['recipe_id'] ?? '') as String,
      recipeTitle: (recipe?['title'] ?? 'Cooked recipe') as String,
      recipeImageUrl: recipe?['image_url'] as String?,
      selectedServings: _double(json['selected_servings'] ?? 1),
      status: (json['status'] ?? 'confirmed') as String,
      confirmedAt: DateTime.parse(
        (json['confirmed_at'] ?? json['created_at']) as String,
      ),
      deductionApplied: (json['deduction_applied'] ?? false) as bool,
    );
  }
}

class RecipeViewHistoryEntry {
  const RecipeViewHistoryEntry({
    required this.recipeId,
    required this.recipeTitle,
    required this.viewedAt,
    this.recipeImageUrl,
  });

  final String recipeId;
  final String recipeTitle;
  final String? recipeImageUrl;
  final DateTime viewedAt;

  factory RecipeViewHistoryEntry.fromJson(Map<String, dynamic> json) {
    final recipe = json['recipes'] as Map<String, dynamic>?;
    return RecipeViewHistoryEntry(
      recipeId: json['recipe_id'] as String,
      recipeTitle: (recipe?['title'] ?? 'Recipe') as String,
      recipeImageUrl: recipe?['image_url'] as String?,
      viewedAt: DateTime.parse(json['viewed_at'] as String),
    );
  }
}

class RecipeIngredient {
  const RecipeIngredient({
    required this.name,
    required this.quantity,
    required this.unit,
    this.note,
  });
  final String name;
  final double quantity;
  final String unit;
  final String? note;

  factory RecipeIngredient.fromJson(Map<String, dynamic> json) {
    final relation = json['ingredients'] ?? json['ingredient'];
    final relatedIngredient = relation is Map
        ? Map<String, dynamic>.from(relation)
        : relation is List && relation.isNotEmpty && relation.first is Map
            ? Map<String, dynamic>.from(relation.first as Map)
            : null;
    final rawName = relatedIngredient?['name'] ??
        relatedIngredient?['ingredient_name'] ??
        json['ingredient_name'] ??
        json['name'] ??
        (relation is String ? relation : null) ??
        'Ingredient';
    final rawUnit = json['unit'] ?? '';
    final rawNote = json['preparation_note'] ?? json['note'];

    return RecipeIngredient(
      name: rawName.toString(),
      quantity: _double(json['quantity']),
      unit: RecipeSanitizer.sanitizeText(rawUnit.toString()),
      note: rawNote?.toString(),
    );
  }
}

class Recipe {
  const Recipe({
    required this.id,
    required this.title,
    required this.description,
    required this.instructions,
    this.ingredients = const [],
    this.mealType = 'dinner',
    this.difficulty = 'easy',
    this.prepTime = 0,
    this.cookTime = 0,
    this.baseServings = 1,
    this.calories,
    this.protein,
    this.cuisine,
    this.imageUrl,
    this.dietaryTags = const [],
    this.allergenTags = const [],
    this.weatherTags = const [],
    this.datasetSource,
    this.sourceRecordId,
    this.sourceText,
  });

  final String id;
  final String title;
  final String description;
  final List<String> instructions;
  final List<RecipeIngredient> ingredients;
  final String mealType;
  final String difficulty;
  final int prepTime;
  final int cookTime;
  final double baseServings;
  final int? calories;
  final double? protein;
  final String? cuisine;
  final String? imageUrl;
  final List<String> dietaryTags;
  final List<String> allergenTags;
  final List<String> weatherTags;
  final String? datasetSource;
  final String? sourceRecordId;
  final String? sourceText;
  bool get isHowToCook => datasetSource == 'howtocook';
  String? get quantityNotes {
    final text = sourceText;
    if (text == null) return null;
    for (final section in text.split(RegExp(r'^##\s+', multiLine: true))) {
      if ((section.startsWith('计算') || section.startsWith('Quantities')) &&
          section.contains('\n')) {
        return RecipeSanitizer.sanitizeText(
          section.substring(section.indexOf('\n') + 1).trim(),
        );
      }
    }
    return null;
  }

  bool get hasKnownTime => prepTime + cookTime > 0;
  String get timeLabel =>
      hasKnownTime ? '${prepTime + cookTime} min' : 'Time not specified';

  factory Recipe.fromJson(Map<String, dynamic> json) {
    final rawTitle = (json['title'] ?? 'Recipe') as String;
    final title = RecipeSanitizer.sanitizeTitle(rawTitle);
    final rawDesc = (json['description'] ?? '') as String;
    final description = RecipeSanitizer.sanitizeDescription(rawDesc, title);
    final rawInstructions = _instructionSteps(json);
    // Recipe text shown in the app must be English-only, including source datasets.
    final instructions = RecipeSanitizer.sanitizeInstructions(rawInstructions);
    final rawCuisine = json['cuisine_type'] as String?;
    final cuisine = rawCuisine == null ? null : RecipeSanitizer.sanitizeText(rawCuisine);

    return Recipe(
      id: json['id'] as String,
      title: title,
      description: description,
      instructions: instructions,
      ingredients: _ingredientsFromJson(json),
      mealType: RecipeSanitizer.sanitizeText(
        (json['meal_type'] ?? 'dinner') as String,
      ),
      difficulty: RecipeSanitizer.sanitizeText(
        (json['difficulty'] ?? 'easy') as String,
      ),
      prepTime: _int(json['prep_time']),
      cookTime: _int(json['cook_time']),
      baseServings: _double(json['base_servings'] ?? 1),
      calories: json['calories'] == null ? null : _int(json['calories']),
      protein: json['protein_content'] == null
          ? null
          : _double(json['protein_content']),
      cuisine: cuisine,
      imageUrl: json['image_url'] as String?,
      dietaryTags: (json['dietary_tags'] as List? ?? const [])
          .map((tag) => RecipeSanitizer.sanitizeText(tag.toString()))
          .where((tag) => tag.isNotEmpty)
          .toList(),
      allergenTags: (json['allergen_tags'] as List? ?? const [])
          .map((tag) => RecipeSanitizer.sanitizeText(tag.toString()))
          .where((tag) => tag.isNotEmpty)
          .toList(),
      weatherTags: (json['weather_tags'] as List? ?? const [])
          .map((tag) => RecipeSanitizer.sanitizeText(tag.toString()))
          .where((tag) => tag.isNotEmpty)
          .toList(),
      datasetSource: json['dataset_source'] as String?,
      sourceRecordId: json['source_record_id'] as String?,
      sourceText:
          (json['nutritional_info'] as Map?)?['source_text'] as String?,
    );
  }

  static List<String> _instructionSteps(Map<String, dynamic> json) {
    final raw = List<String>.from(json['instructions'] ?? const [])
        .map((step) => step.trim())
        .where((step) => step.isNotEmpty)
        .toList();
    if (raw.length != 1 || json['dataset_source'] == 'howtocook') return raw;

    final sentences = RegExp(r'[^.!?]+(?:[.!?]+|$)')
        .allMatches(raw.first)
        .map((match) => match.group(0)!.trim())
        .where((sentence) => sentence.isNotEmpty)
        .toList();
    if (sentences.length <= 3) return sentences;

    return List.generate(3, (index) {
      final start = sentences.length * index ~/ 3;
      final end = sentences.length * (index + 1) ~/ 3;
      return sentences.sublist(start, end).join(' ');
    }).where((step) => step.isNotEmpty).toList();
  }

  static List<RecipeIngredient> _ingredientsFromJson(
    Map<String, dynamic> json,
  ) {
    final rawList = ((json['recipe_ingredients'] ?? const []) as List)
        .map((item) => RecipeIngredient.fromJson(item as Map<String, dynamic>))
        .toList();

    final result = <RecipeIngredient>[];
    for (final item in rawList) {
      final cleanName = RecipeSanitizer.sanitizeIngredientName(item.name);
      final cleanNote = item.note == null ? null : RecipeSanitizer.sanitizeText(item.note!);
      result.add(
        RecipeIngredient(
          name: cleanName,
          quantity: item.quantity,
          unit: item.unit,
          note: cleanNote,
        ),
      );
    }

    final known = result.map((item) => item.name.trim().toLowerCase()).toSet();

    final rawIngredients = json['ingredients'];
    if (rawIngredients is List) {
      for (final raw in rawIngredients) {
        final rawName = raw is Map
            ? (raw['name'] ?? raw['ingredient_name'] ?? raw['title'])
            : raw;
        if (rawName == null) continue;
        final name =
            RecipeSanitizer.sanitizeIngredientName(rawName.toString().trim());
        if (name.isEmpty ||
            name == 'Ingredient' ||
            !known.add(name.toLowerCase())) {
          continue;
        }
        result.add(RecipeIngredient(name: name, quantity: 1, unit: ''));
      }
    }
    return result;
  }
}

class WeatherSnapshot {
  const WeatherSnapshot({
    required this.locationName,
    required this.temperatureC,
    required this.humidityPercent,
    required this.condition,
    required this.recordedAt,
  });

  final String locationName;
  final double temperatureC;
  final double humidityPercent;
  final String condition;
  final DateTime recordedAt;

  factory WeatherSnapshot.fromJson(Map<String, dynamic> json) =>
      WeatherSnapshot(
        locationName: (json['location_name'] ?? 'Current location') as String,
        temperatureC: _double(json['temperature_c']),
        humidityPercent: _double(json['humidity_percent']),
        condition: (json['condition'] ?? 'unknown') as String,
        recordedAt: DateTime.parse(json['recorded_at'] as String),
      );
}

class PantryIngredientMatch {
  const PantryIngredientMatch({
    required this.name,
    required this.pantryQuantity,
    required this.pantryUnit,
    required this.recipeQuantity,
    required this.recipeUnit,
    this.quantitySufficient,
  });
  final String name;
  final double pantryQuantity;
  final String pantryUnit;
  final double recipeQuantity;
  final String recipeUnit;
  final bool? quantitySufficient;
}

class RecommendationInsight {
  const RecommendationInsight({
    required this.score,
    required this.reasons,
    required this.availableIngredientCount,
    required this.requiredIngredientCount,
    this.pantryMatches = const [],
  });
  final double score;
  final List<String> reasons;
  final int availableIngredientCount;
  final int requiredIngredientCount;
  final List<PantryIngredientMatch> pantryMatches;
  double get pantryMatch => requiredIngredientCount == 0
      ? 0
      : availableIngredientCount / requiredIngredientCount;
}

class PantryNotification {
  const PantryNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    required this.isRead,
    required this.createdAt,
    this.pantryItemId,
  });

  final String id;
  final String type;
  final String title;
  final String message;
  final bool isRead;
  final DateTime createdAt;
  final String? pantryItemId;

  factory PantryNotification.fromJson(Map<String, dynamic> json) =>
      PantryNotification(
        id: json['id'] as String,
        type: json['type'] as String,
        title: json['title'] as String,
        message: json['message'] as String,
        isRead: (json['is_read'] ?? false) as bool,
        createdAt: DateTime.parse(json['created_at'] as String),
        pantryItemId: json['pantry_item_id'] as String?,
      );
}

class HealthRecord {
  const HealthRecord({
    required this.id,
    required this.type,
    required this.value,
    required this.unit,
    required this.recordedAt,
    this.source = 'manual',
    this.metadata = const {},
  });
  final String id;
  final String type;
  final double value;
  final String unit;
  final DateTime recordedAt;
  final String source;
  final Map<String, dynamic> metadata;

  factory HealthRecord.fromJson(Map<String, dynamic> json) => HealthRecord(
        id: json['id'] as String,
        type: json['record_type'] as String,
        value: _double(json['value']),
        unit: json['unit'] as String,
        recordedAt: DateTime.parse(json['recorded_at'] as String),
        source: (json['source'] ?? 'manual') as String,
        metadata: Map<String, dynamic>.from(
          (json['metadata'] as Map?) ?? const {},
        ),
      );
}
