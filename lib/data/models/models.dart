enum ExpiryStatus { fresh, expiringSoon, expired, unknown }

double _double(dynamic value) => value == null ? 0 : (value as num).toDouble();

class Profile {
  const Profile({
    required this.id,
    this.displayName = '',
    this.avatarUrl,
    this.allergies = const [],
    this.dietaryRestrictions = const [],
    this.preferredCuisines = const [],
    this.preferredMealTypes = const [],
    this.healthGoal = 'maintenance',
    this.expiryWarningDays = 3,
    this.notificationEnabled = true,
    this.healthConnectEnabled = false,
    this.maxPrepTime = 60,
  });

  final String id;
  final String displayName;
  final String? avatarUrl;
  final List<String> allergies;
  final List<String> dietaryRestrictions;
  final List<String> preferredCuisines;
  final List<String> preferredMealTypes;
  final String healthGoal;
  final int expiryWarningDays;
  final bool notificationEnabled;
  final bool healthConnectEnabled;
  final int maxPrepTime;

  factory Profile.fromJson(Map<String, dynamic> json) => Profile(
    id: json['id'] as String,
    displayName: (json['display_name'] ?? json['username'] ?? '') as String,
    avatarUrl: json['avatar_url'] as String?,
    allergies: List<String>.from(json['allergies'] ?? const []),
    dietaryRestrictions: List<String>.from(
      json['dietary_restrictions'] ?? const [],
    ),
    preferredCuisines: List<String>.from(
      json['preferred_cuisines'] ?? const [],
    ),
    preferredMealTypes: List<String>.from(
      json['preferred_meal_types'] ?? const [],
    ),
    healthGoal: (json['health_goal'] ?? 'maintenance') as String,
    expiryWarningDays: (json['expiry_warning_days'] ?? 3) as int,
    notificationEnabled: (json['notification_enabled'] ?? true) as bool,
    healthConnectEnabled: (json['health_connect_enabled'] ?? false) as bool,
    maxPrepTime: (json['max_prep_time'] ?? 60) as int,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'display_name': displayName,
    'allergies': allergies,
    'dietary_restrictions': dietaryRestrictions,
    'preferred_cuisines': preferredCuisines,
    'preferred_meal_types': preferredMealTypes,
    'health_goal': healthGoal,
    'expiry_warning_days': expiryWarningDays,
    'notification_enabled': notificationEnabled,
    'health_connect_enabled': healthConnectEnabled,
    'max_prep_time': maxPrepTime,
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
    final rawStatus = (json['expiry_status'] ?? 'unknown') as String;
    return PantryItem(
      id: json['id'] as String,
      userId: json['user_id'] as String?,
      pantryId: json['pantry_id'] as String?,
      ingredientId: json['ingredient_id'] as String?,
      name: json['name'] as String,
      quantity: _double(json['quantity']),
      unit: (json['unit'] ?? '') as String,
      purchaseDate: json['purchase_date'] == null
          ? null
          : DateTime.parse(json['purchase_date'] as String),
      expiryDate: json['expiry_date'] == null
          ? null
          : DateTime.parse(json['expiry_date'] as String),
      category: (json['category'] ?? 'other') as String,
      brand: json['brand'] as String?,
      remark: json['remark'] as String?,
      lowStockThreshold: _double(json['low_stock_threshold']),
      source: (json['source'] ?? 'manual') as String,
      expiryStatus: switch (rawStatus) {
        'fresh' => ExpiryStatus.fresh,
        'expiring_soon' => ExpiryStatus.expiringSoon,
        'expired' => ExpiryStatus.expired,
        _ => ExpiryStatus.unknown,
      },
      isLowStock: (json['is_low_stock'] ?? false) as bool,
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
    'expiry_date': expiryDate?.toIso8601String().split('T').first,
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
  });

  final String id;
  final String name;
  final double quantity;
  final String unit;
  final bool isPurchased;
  final String? recipeId;
  final String source;
  final String? recipeTitle;

  factory ShoppingItem.fromJson(Map<String, dynamic> json) => ShoppingItem(
    id: json['id'] as String,
    name: json['item_name'] as String,
    quantity: _double(json['quantity']),
    unit: (json['unit'] ?? '') as String,
    isPurchased: (json['is_purchased'] ?? false) as bool,
    recipeId: json['recipe_id'] as String?,
    source: (json['source'] ?? 'manual') as String,
    recipeTitle:
        (json['recipes'] as Map<String, dynamic>?)?['title'] as String?,
  );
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

  factory RecipeIngredient.fromJson(Map<String, dynamic> json) =>
      RecipeIngredient(
        name:
            ((json['ingredients'] as Map<String, dynamic>?)?['name'] ??
                    json['name'] ??
                    'Ingredient')
                as String,
        quantity: _double(json['quantity']),
        unit: (json['unit'] ?? '') as String,
        note: json['preparation_note'] as String?,
      );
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

  factory Recipe.fromJson(Map<String, dynamic> json) => Recipe(
    id: json['id'] as String,
    title: json['title'] as String,
    description: (json['description'] ?? '') as String,
    instructions: List<String>.from(json['instructions'] ?? const []),
    ingredients: ((json['recipe_ingredients'] ?? const []) as List)
        .map((item) => RecipeIngredient.fromJson(item as Map<String, dynamic>))
        .toList(),
    mealType: (json['meal_type'] ?? 'dinner') as String,
    difficulty: (json['difficulty'] ?? 'easy') as String,
    prepTime: (json['prep_time'] ?? 0) as int,
    cookTime: (json['cook_time'] ?? 0) as int,
    baseServings: _double(json['base_servings'] ?? 1),
    calories: json['calories'] as int?,
    protein: json['protein_content'] == null
        ? null
        : _double(json['protein_content']),
    cuisine: json['cuisine_type'] as String?,
    imageUrl: json['image_url'] as String?,
    dietaryTags: List<String>.from(json['dietary_tags'] ?? const []),
    allergenTags: List<String>.from(json['allergen_tags'] ?? const []),
    weatherTags: List<String>.from(json['weather_tags'] ?? const []),
  );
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

class RecommendationInsight {
  const RecommendationInsight({
    required this.score,
    required this.reasons,
    required this.availableIngredientCount,
    required this.requiredIngredientCount,
  });

  final double score;
  final List<String> reasons;
  final int availableIngredientCount;
  final int requiredIngredientCount;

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
  });
  final String id;
  final String type;
  final double value;
  final String unit;
  final DateTime recordedAt;
  final String source;

  factory HealthRecord.fromJson(Map<String, dynamic> json) => HealthRecord(
    id: json['id'] as String,
    type: json['record_type'] as String,
    value: _double(json['value']),
    unit: json['unit'] as String,
    recordedAt: DateTime.parse(json['recorded_at'] as String),
    source: (json['source'] ?? 'manual') as String,
  );
}
