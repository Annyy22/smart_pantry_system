import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/models/models.dart';
import '../data/repositories/auth_repository.dart';
import '../data/repositories/smart_pantry_repository.dart';
import '../data/services/recommendation_engine.dart';
import '../data/services/local_notification_service.dart';
import '../core/utils/recipe_sanitizer.dart';

abstract class LoadableViewModel extends ChangeNotifier {
  bool isLoading = false;
  String? error;

  Future<T?> guard<T>(Future<T> Function() action) async {
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      return await action();
    } catch (exception) {
      error = _friendlyError(exception);
      return null;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> command(Future<void> Function() action) async {
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      await action();
      return true;
    } catch (exception) {
      error = _friendlyError(exception);
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  String _friendlyError(Object exception) {
    if (exception is AuthApiException) {
      switch (exception.code) {
        case 'over_email_send_rate_limit':
          final seconds = RegExp(r'after (\d+) seconds')
              .firstMatch(exception.message)
              ?.group(1);
          return seconds == null
              ? 'Too many email requests. Please wait before trying again.'
              : 'Please wait $seconds seconds before requesting another email.';
        case 'invalid_credentials':
          return 'Incorrect email address or password.';
        case 'email_not_confirmed':
          return 'Please confirm your email address before signing in.';
        case 'user_already_exists':
        case 'email_exists':
          return 'An account with this email address already exists.';
        case 'weak_password':
          return 'Please use a stronger password with at least 8 characters.';
        case 'signup_disabled':
          return 'New account registration is currently unavailable.';
        case 'email_address_invalid':
          return 'Please enter a valid email address.';
        case 'unexpected_failure':
          final detail = exception.message.toLowerCase();
          if (detail.contains('recovery email')) {
            return 'We could not send your password reset email. Please try again shortly. If this keeps happening, contact support.';
          }
          if (detail.contains('confirmation email')) {
            return 'We could not send your confirmation email. Please try again shortly. If this keeps happening, contact support.';
          }
          return 'The email service could not complete this request. Please try again shortly.';
      }
      return exception.message;
    }

    if (exception is AuthException) {
      final detail = exception.message.toLowerCase();
      if (detail.contains('error sending recovery email')) {
        return 'We could not send your password reset email. Please try again shortly. If this keeps happening, contact support.';
      }
      if (detail.contains('error sending confirmation email')) {
        return 'We could not send your confirmation email. Please try again shortly. If this keeps happening, contact support.';
      }
      return exception.message;
    }

    if (exception is PostgrestException) {
      if (exception.code == '42703' &&
          exception.message.contains('shopping_list_items.recipe_id')) {
        return 'The shopping-list database is missing the recipe link column. Apply the latest Smart Pantry database migration and try again.';
      }
      if ((exception.code == '42P01' || exception.code == 'PGRST205') &&
          exception.message.contains('recipe_user_actions')) {
        return 'Recipe Likes and Saved items need the latest Smart Pantry database migration.';
      }
      if (exception.code == '42P01' &&
          exception.message.contains('cooking_history')) {
        return 'Cooking history is not installed in the database yet. Apply the latest Smart Pantry database migration and try again.';
      }
      return exception.message;
    }

    final str = exception.toString();
    if (str.contains('TimeoutException')) {
      return 'Ingredient recognition took too long. Please try again with a clearer photo.';
    }
    if (str.contains('ClientFailed to fetch')) {
      return 'Cannot connect to the AI recognition service. Check your internet connection and try again.';
    }
    if (str.contains('OPENAI_CREDITS_EXHAUSTED') ||
        str.toLowerCase().contains('no available credits')) {
      return 'Ingredient recognition is temporarily unavailable. Please try again later, or add the ingredient manually.';
    }
    if (str.contains('VISION_PROVIDERS_RATE_LIMITED') ||
        str.contains('GEMINI_QUOTA_EXCEEDED') ||
        str.contains('429') ||
        str.toLowerCase().contains('rate limit')) {
      return 'Ingredient recognition is busy right now. Please wait a moment and try again.';
    }
    if (str.contains('MISSING_VISION_PROVIDER_KEYS') ||
        str.contains('OPENAI_FALLBACK_NOT_CONFIGURED') ||
        str.contains('OPENAI_AUTH_FAILED') ||
        str.contains('GEMINI_API_KEY') ||
        str.contains('OPENAI_API_KEY')) {
      return 'Ingredient recognition is not configured correctly right now. Please add the item manually or contact support.';
    }
    if (str.contains('VISION_PROVIDERS_UNAVAILABLE') ||
        str.contains('GEMINI_PROVIDER_UNAVAILABLE') ||
        str.contains('GEMINI_NETWORK_UNAVAILABLE') ||
        str.contains('GEMINI_PROVIDER_ERROR') ||
        str.contains('OPENAI_PROVIDER_ERROR') ||
        str.contains('FunctionException') ||
        str.contains('FunctionsException') ||
        str.contains('recognize-ingredients')) {
      return 'We could not connect to the ingredient recognition service. Check your internet connection and try again, or add the item manually.';
    }

    return str.replaceFirst('Exception: ', '');
  }
}

class AuthViewModel extends LoadableViewModel {
  AuthViewModel(this._repository);
  final AuthRepository _repository;

  // A disabled button is useful UI feedback, but it is not a sufficient
  // concurrency guard: two taps can arrive before Flutter rebuilds. Keep one
  // authentication/email operation in flight at a time so a single user
  // action can never fan out into multiple signup/recovery email requests.
  bool _authRequestInFlight = false;
  Future<bool> _runEmailRequest(Future<void> Function() action) {
    // Supabase owns the email-send cooldown and returns the exact remaining
    // wait time. Do not add a second local timer: failed SMTP attempts must
    // remain retryable, and successful requests must use Supabase's actual
    // per-user rate limit rather than a guessed client-side duration.
    return _runAuthRequest(action);
  }

  Future<bool> _runAuthRequest(Future<void> Function() action) async {
    if (_authRequestInFlight) return false;
    _authRequestInFlight = true;
    try {
      return await command(action);
    } finally {
      _authRequestInFlight = false;
    }
  }

  Future<bool> signIn(String email, String password) =>
      _runAuthRequest(() => _repository.signIn(email, password));

  Future<bool> signUp(String name, String email, String password) =>
      _runEmailRequest(
        () => _repository.signUp(
          email: email,
          password: password,
          displayName: name,
        ),
      );

  Future<bool> resetPassword(String email) =>
      _runEmailRequest(() => _repository.sendPasswordReset(email));

  Future<bool> verifyPasswordResetOtp(String email, String token) =>
      _runAuthRequest(() => _repository.verifyPasswordResetOtp(email, token));

  Future<bool> resendConfirmation(String email) =>
      _runEmailRequest(() => _repository.resendConfirmation(email));

  Future<bool> updateRecoveredPassword(String newPassword) =>
      _runAuthRequest(() => _repository.updatePassword(newPassword));

  Future<bool> verifyCurrentPassword(String currentPassword) =>
      _runAuthRequest(() => _repository.verifyCurrentPassword(currentPassword));

  Future<bool> setNewPassword(String newPassword) =>
      _runAuthRequest(() => _repository.setNewPassword(newPassword));

  Future<void> signOut() => _repository.signOut();
}

class ProfileViewModel extends LoadableViewModel {
  ProfileViewModel(this._repository);
  final SmartPantryRepository _repository;
  Profile? profile;

  Future<void> load({bool forceRefresh = false}) async {
    if (!forceRefresh && profile != null) return;
    final loaded = await guard(() => _repository.getProfile(forceRefresh));
    if (loaded != null) {
      profile = loaded;
      await LocalNotificationService.setEnabled(loaded.notificationEnabled);
      notifyListeners();
    }
  }

  Future<String?> uploadAvatar(Uint8List bytes, String extension) =>
      guard(() => _repository.uploadAvatar(bytes, extension));

  Future<bool> save(Profile value) async {
    final saved = await guard(() => _repository.saveProfile(value));
    if (saved != null) {
      profile = saved;
      await LocalNotificationService.setEnabled(saved.notificationEnabled);
      notifyListeners();
    }
    return saved != null;
  }

  Future<bool> completeOnboarding(Profile value) async {
    final saved = await guard(() => _repository.completeOnboarding(value));
    if (saved != null) {
      profile = saved;
      await LocalNotificationService.setEnabled(saved.notificationEnabled);
      notifyListeners();
    }
    return saved != null;
  }
}

class PantryViewModel extends LoadableViewModel {
  PantryViewModel(this._repository);
  final SmartPantryRepository _repository;
  List<PantryItem> items = [];
  String query = '';
  String statusFilter = 'all';
  Future<void>? _loadOperation;

  List<PantryItem> get visibleItems => items.where((item) {
        final matchesText =
            item.name.toLowerCase().contains(query.toLowerCase());
        final matchesStatus = statusFilter == 'all' ||
            (statusFilter == 'fresh' &&
                item.expiryStatus == ExpiryStatus.fresh) ||
            (statusFilter == 'expiring' &&
                item.expiryStatus == ExpiryStatus.expiringSoon) ||
            (statusFilter == 'expired' &&
                item.expiryStatus == ExpiryStatus.expired) ||
            (statusFilter == 'low' && item.isLowStock);
        return matchesText && matchesStatus;
      }).toList();

  int get freshCount =>
      items.where((item) => item.expiryStatus == ExpiryStatus.fresh).length;
  int get expiringCount => items
      .where((item) => item.expiryStatus == ExpiryStatus.expiringSoon)
      .length;
  int get expiredCount =>
      items.where((item) => item.expiryStatus == ExpiryStatus.expired).length;
  int get lowStockCount => items.where((item) => item.isLowStock).length;

  void search(String value) {
    query = value;
    notifyListeners();
  }

  void filter(String value) {
    statusFilter = value;
    notifyListeners();
  }

  Future<void> load({bool forceRefresh = false}) {
    // Share active in-flight load operations to prevent redundant parallel requests,
    // but allow explicit forceRefresh requests to start a new fetch.
    final active = _loadOperation;
    if (active != null && !forceRefresh) return active;
    final operation = _loadOnce(forceRefresh: forceRefresh);
    _loadOperation = operation;
    return operation.whenComplete(() {
      if (identical(_loadOperation, operation)) _loadOperation = null;
    });
  }

  Future<void> _loadOnce({bool forceRefresh = false}) async {
    await guard(() async {
      items = await _repository.getPantryItems(forceRefresh);
    });
  }

  Future<bool> save(PantryItem item, {required bool isNew}) async {
    final succeeded = await command(
      () => isNew
          ? _repository.addPantryItem(item)
          : _repository.updatePantryItem(item),
    );
    if (!succeeded) return false;
    await load(forceRefresh: true);
    return true;
  }

  Future<void> delete(String id) async {
    await command(() => _repository.deletePantryItem(id));
    await load(forceRefresh: true);
  }

  Future<int?> deleteExpired() async {
    final count = await guard<int>(_repository.deleteExpiredPantryItems);
    if (count != null) await load(forceRefresh: true);
    return count;
  }

  Future<List<RecognizedPantryIngredient>?> recognize(Uint8List bytes, String mimeType) =>
      guard(() => _repository.recognizeIngredient(bytes, mimeType));
}

class VoiceShoppingItemResult {
  const VoiceShoppingItemResult({
    required this.name,
    required this.quantity,
    required this.unit,
  });

  final String name;
  final double quantity;
  final String unit;
}

class ShoppingViewModel extends LoadableViewModel {
  ShoppingViewModel(this._repository);
  final SmartPantryRepository _repository;
  List<ShoppingItem> items = [];

  int get remaining => items.where((item) => !item.isPurchased).length;

  Future<void> load() async {
    final loaded = await guard(_repository.getShoppingItems);
    if (loaded != null) {
      items = loaded;
      notifyListeners();
    }
  }

  Future<bool> add(
    String name,
    double quantity,
    String unit, {
    String? recipeId,
  }) async {
    final succeeded = await command(
      () => _repository.addShoppingItem(
        name: name,
        quantity: quantity,
        unit: unit,
        recipeId: recipeId,
        source: recipeId == null ? 'manual' : 'recipe',
      ),
    );
    if (!succeeded) return false;
    await load();
    return true;
  }

  Future<List<VoiceShoppingItemResult>> extractVoiceItems(
    String transcript,
  ) async {
    final response = await Supabase.instance.client.functions.invoke(
      'extract-shopping-items',
      body: {'transcript': transcript},
    );
    if (response.status < 200 || response.status >= 300) {
      final data = response.data;
      final message = data is Map
          ? (data['error']?.toString() ?? 'AI voice extraction failed.')
          : 'AI voice extraction failed.';
      throw Exception(message);
    }

    final data = response.data;
    if (data is! Map || data['items'] is! List) return const [];
    final results = <VoiceShoppingItemResult>[];
    for (final raw in data['items'] as List) {
      if (raw is! Map || raw['name'] is! String) continue;
      final name = (raw['name'] as String).trim();
      final quantity = (raw['quantity'] as num?)?.toDouble() ?? 1;
      final unit = (raw['unit'] as String?)?.trim() ?? 'item';
      if (name.isEmpty || quantity <= 0 || quantity > 10000) continue;
      results.add(VoiceShoppingItemResult(
        name: name,
        quantity: quantity,
        unit: unit.isEmpty ? 'item' : unit,
      ));
    }
    return results;
  }

  Future<bool> edit(ShoppingItem item) async {
    final succeeded = await command(() => _repository.updateShoppingItem(item));
    if (!succeeded) return false;
    await load();
    return true;
  }

  Future<void> toggle(ShoppingItem item) async {
    await command(
      () => _repository.updateShoppingItem(
        ShoppingItem(
          id: item.id,
          name: item.name,
          quantity: item.quantity,
          unit: item.unit,
          isPurchased: !item.isPurchased,
          recipeId: item.recipeId,
          source: item.source,
          recipeTitle: item.recipeTitle,
          purchasedAt: item.isPurchased ? null : DateTime.now(),
        ),
      ),
    );
    await load();
  }

  Future<void> delete(String id) async {
    await command(() => _repository.deleteShoppingItem(id));
    await load();
  }

  Future<bool> completeSelected(Iterable<String> ids) async {
    final succeeded = await command(
      () => _repository.completeShoppingItems(ids.toList()),
    );
    if (succeeded) await load();
    return succeeded;
  }

  Future<bool> deleteSelected(Iterable<String> ids) async {
    final succeeded = await command(
      () => _repository.deleteShoppingItems(ids.toList()),
    );
    if (succeeded) await load();
    return succeeded;
  }
}

class RecipeViewModel extends LoadableViewModel {
  RecipeViewModel(this._repository, {RecommendationEngine? engine})
      : _engine = engine ?? RecommendationEngine();

  final SmartPantryRepository _repository;
  final RecommendationEngine _engine;
  List<Recipe> recipes = [];
  Map<String, RecommendationInsight> insights = {};
  WeatherSnapshot? weather;
  String query = '';
  String difficulty = 'all';
  int minMinutes = 0;
  int maxMinutes = 0;
  bool isRefreshingRecommendations = false;
  DateTime? lastRecommendationRefresh;
  List<String> _preferredMealTypes = const [];
  bool get hasPreferredMealTypes => _preferredMealTypes.isNotEmpty;

  String _normaliseMealType(String value) => value
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[_-]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ');

  bool _matchesPreferredMealType(Recipe recipe) {
    if (_preferredMealTypes.isEmpty) return true;
    final recipeType = _normaliseMealType(recipe.mealType);
    return _preferredMealTypes.any(
      (preferred) => _normaliseMealType(preferred) == recipeType,
    );
  }

  List<Recipe> filterByPreferredMealTypes(Iterable<Recipe> values) =>
      values.where(_matchesPreferredMealType).toList(growable: false);

  List<Recipe> get rankedRecipes {
    final result = recipes
        .where((recipe) =>
            insights.containsKey(recipe.id) &&
            _matchesPreferredMealType(recipe))
        .toList();
    result.sort(
      (a, b) =>
          (insights[b.id]?.score ?? 0).compareTo(insights[a.id]?.score ?? 0),
    );
    return result;
  }

  List<Recipe> get visibleRecipes {
    // An explicit search should not be hidden by the user's preferred meal
    // type. Keep recommendation-engine exclusions (including allergy and
    // dietary-safety exclusions), but let users search the safe catalogue.
    final searchableRecipes = query.trim().isEmpty
        ? rankedRecipes
        : recipes.where((recipe) => insights.containsKey(recipe.id)).toList()
          ..sort((a, b) =>
              (insights[b.id]?.score ?? 0).compareTo(insights[a.id]?.score ?? 0));

    final filtered = searchableRecipes.where((recipe) {
      final search = query.trim().toLowerCase();
      final rawTitle = recipe.title.toLowerCase();
      final englishTitle =
          RecipeSanitizer.toEnglish(recipe.title, fallback: '').toLowerCase();
      final searchText = [
        rawTitle,
        englishTitle,
        recipe.cuisine ?? '',
        ...recipe.ingredients.map((ingredient) => ingredient.name),
      ].join(' ').toLowerCase();

      // Imported HowToCook records may keep their original Chinese title.
      // Keep common English names as searchable aliases so users can still
      // find the recipe by the name they expect to see in the app.
      final isYangzhouFriedRice = rawTitle.contains('扬州炒饭') ||
          rawTitle.contains('揚州炒飯') ||
          searchText.contains('yangzhou fried rice') ||
          searchText.contains('yang chow fried rice');
      final searchableText = isYangzhouFriedRice
          ? '$searchText yangzhou fried rice yang chow fried rice fried rice 扬州炒饭 揚州炒飯'
          : searchText;
      final matchesText = search.isEmpty || searchableText.contains(search);
      final matchesDifficulty =
          difficulty == 'all' || recipe.difficulty == difficulty;
      final totalMinutes = recipe.prepTime + recipe.cookTime;
      final matchesTime = maxMinutes == 0 ||
          (recipe.hasKnownTime &&
              totalMinutes >= minMinutes && totalMinutes <= maxMinutes);
      return matchesText && matchesDifficulty && matchesTime;
    }).toList();

    // Deduplicate by recipe.id to prevent duplicate keys in SliverGrid/ListView
    final seenIds = <String>{};
    final uniqueFiltered = filtered.where((r) => seenIds.add(r.id)).toList();

    // Rotate only the highest-priority suggestion pool, keeping the priority
    // ranking inside that pool and leaving the remaining catalogue afterwards.
    // This lets users discover different top recommendations between visits.
    final poolSize = uniqueFiltered.length < 20 ? uniqueFiltered.length : 20;
    if (poolSize < 2 || _recommendationOffset == 0) return uniqueFiltered;
    final offset = _recommendationOffset % poolSize;
    return [
      ...uniqueFiltered.take(poolSize).skip(offset),
      ...uniqueFiltered.take(poolSize).take(offset),
      ...uniqueFiltered.skip(poolSize),
    ];
  }

  RecommendationInsight? insightFor(Recipe recipe) => insights[recipe.id];

  void search(String value) {
    query = value;
    notifyListeners();
  }

  void setDifficulty(String value) {
    difficulty = value;
    notifyListeners();
  }

  void setTimeRange(int min, int max) {
    minMinutes = min;
    maxMinutes = max;
    notifyListeners();
  }

  Future<void> load() async {
    final loadedRecipes = await guard(_repository.getRecipes);
    if (loadedRecipes == null) return;
    recipes = loadedRecipes;
    insights = {
      for (final recipe in loadedRecipes)
        recipe.id: RecommendationInsight(
          score: 0,
          reasons: const ['Available in the recipe catalogue'],
          availableIngredientCount: 0,
          requiredIngredientCount: recipe.ingredients.length,
        ),
    };
    notifyListeners();

    // The recipe catalogue is enough for Cook by Ingredients and recipe
    // browsing. Do not make those screens wait for profile/pantry/health/
    // weather recommendation work to finish.
    unawaited(refreshRecommendations());
  }

  int _recommendationOffset = 0;
  Completer<void>? _refreshCompletion;
  List<Recipe> get homeRecommendations {
    final pool = rankedRecipes.take(20).toList();
    if (pool.isEmpty) return [];
    final seenIds = <String>{};
    final uniquePool = pool.where((r) => seenIds.add(r.id)).toList();
    if (uniquePool.isEmpty) return [];

    final targetCount = math.min(5, uniquePool.length);
    final result = <Recipe>[];
    for (var i = 0; i < uniquePool.length && result.length < targetCount; i++) {
      final item = uniquePool[(_recommendationOffset + i) % uniquePool.length];
      if (!result.contains(item)) {
        result.add(item);
      }
    }
    return result;
  }

  void _rotateRecommendations() {
    final size = rankedRecipes.take(20).length;
    if (size > 1) {
      _recommendationOffset =
          (_recommendationOffset + (size > 4 ? 4 : 1)) % size;
    }
  }

  Future<void> refreshRecommendations(
      {bool refreshCatalogue = false, bool varySuggestions = false}) async {
    if (isRefreshingRecommendations) {
      await _refreshCompletion?.future;
      if (varySuggestions) {
        _rotateRecommendations();
        notifyListeners();
      }
      return;
    }
    _refreshCompletion = Completer<void>();
    isRefreshingRecommendations = true;
    error = null;
    notifyListeners();
    try {
      if (refreshCatalogue || recipes.isEmpty) {
        recipes =
            await _repository.getRecipes(refreshCatalogue);
      }
      if (recipes.isEmpty) return;

      // Recommendations must use the latest user profile and pantry rows.
      // The repository caches both, so bypass those caches on every refresh.
      final results = await Future.wait<Object>([
        _repository.getProfile(true),
        _repository.getPantryItems(true),
        _repository.getHealthRecords(),
      ]);
      final profile = results[0] as Profile;
      _preferredMealTypes = profile.preferredMealTypes
          .where((value) => value.trim().isNotEmpty)
          .toList(growable: false);
      final pantry = results[1] as List<PantryItem>;
      final health = results[2] as List<HealthRecord>;

      WeatherSnapshot? currentWeather;
      try {
        currentWeather = await _repository.refreshWeather();
      } catch (_) {
        currentWeather = await _repository.getLatestWeather();
      }

      final ranked = _engine.rank(
        recipes: recipes,
        pantry: pantry,
        profile: profile,
        healthRecords: health,
        weather: currentWeather,
      );
      insights = ranked;
      if (varySuggestions) _rotateRecommendations();
      weather = currentWeather;
      lastRecommendationRefresh = DateTime.now();
      notifyListeners();

      try {
        await _repository.saveRecommendationInsights(ranked);
      } catch (_) {
        // Recommendations remain available locally if persistence is offline.
      }
    } catch (exception) {
      error = exception.toString().replaceFirst('Exception: ', '');
    } finally {
      isRefreshingRecommendations = false;
      _refreshCompletion?.complete();
      _refreshCompletion = null;
      notifyListeners();
    }
  }

  Future<void> recordRecipeView(String recipeId) async {
    await _repository.recordRecipeView(recipeId);
  }

  Future<Recipe?> loadDetails(String recipeId) async {
    // The catalogue is optimised for browsing and may already be cached.
    // Recipe Details must always request the full recipe + recipe_ingredients
    // relationship so the ingredient list is not limited by an older catalogue
    // snapshot or a partially populated in-memory Recipe object.
    try {
      final detail = await _repository
          .getRecipeById(recipeId)
          .timeout(const Duration(seconds: 10));
      if (detail.ingredients.isNotEmpty || detail.instructions.isNotEmpty) {
        return detail;
      }
    } catch (_) {
      // Keep the catalogue fallback below so a temporary network failure does
      // not make an otherwise available recipe impossible to open.
    }

    for (final recipe in recipes) {
      if (recipe.id == recipeId) return recipe;
    }
    return null;
  }

  Future<bool> confirmCooking(Recipe recipe, double servings) async {
    final result = await guard(
      () => _repository.confirmCooking(
        recipe.id,
        servings,
        originalQuantities: recipe.isHowToCook,
        recipe: recipe,
      ),
    );
    return result != null;
  }

  Future<int?> addMissingToShoppingList(Recipe recipe, double servings) =>
      guard(
        () => _repository.generateRecipeShoppingList(
          recipe.id,
          servings,
          recipe: recipe,
        ),
      );
}

class RecipeLibraryViewModel extends LoadableViewModel {
  RecipeLibraryViewModel(this._repository);
  final SmartPantryRepository _repository;

  final Set<String> likedRecipeIds = {};
  final Set<String> savedRecipeIds = {};
  final Map<String, DateTime> actionTimes = {};

  List<Recipe> newestFirst(Iterable<Recipe> recipes) => recipes.toList()
    ..sort((a, b) => (actionTimes[b.id] ?? DateTime(1970))
        .compareTo(actionTimes[a.id] ?? DateTime(1970)));

  bool isLiked(String recipeId) => likedRecipeIds.contains(recipeId);
  bool isSaved(String recipeId) => savedRecipeIds.contains(recipeId);

  Future<void> load() async {
    final rows = await guard(_repository.getRecipeActions);
    if (rows == null) return;
    actionTimes
      ..clear()
      ..addEntries(rows.map((row) => MapEntry(row['recipe_id'].toString(),
          DateTime.tryParse(row['updated_at'].toString()) ?? DateTime(1970))));
    likedRecipeIds
      ..clear()
      ..addAll(
        rows
            .where((row) => row['is_liked'] == true)
            .map((row) => row['recipe_id'].toString()),
      );
    savedRecipeIds
      ..clear()
      ..addAll(
        rows
            .where((row) => row['is_saved'] == true)
            .map((row) => row['recipe_id'].toString()),
      );
    notifyListeners();
  }

  Future<bool> toggleLiked(String recipeId) async {
    final next = !isLiked(recipeId);
    final ok = await command(
      () => _repository.setRecipeAction(recipeId, liked: next),
    );
    if (!ok) return false;
    next ? likedRecipeIds.add(recipeId) : likedRecipeIds.remove(recipeId);
    actionTimes[recipeId] = DateTime.now();
    notifyListeners();
    return true;
  }

  Future<bool> toggleSaved(String recipeId) async {
    final next = !isSaved(recipeId);
    final ok = await command(
      () => _repository.setRecipeAction(recipeId, saved: next),
    );
    if (!ok) return false;
    next ? savedRecipeIds.add(recipeId) : savedRecipeIds.remove(recipeId);
    actionTimes[recipeId] = DateTime.now();
    notifyListeners();
    return true;
  }
}

class RecentRecipeHistoryViewModel extends LoadableViewModel {
  RecentRecipeHistoryViewModel(this._repository);
  final SmartPantryRepository _repository;

  List<RecipeViewHistoryEntry> entries = [];
  int days = 7;

  Future<void> load() async {
    final loaded = await guard(() => _repository.getRecentRecipeViews(days: days));
    if (loaded != null) {
      entries = loaded;
      notifyListeners();
    }
  }

  Future<void> setDays(int value) async {
    days = value <= 7 ? 7 : (value <= 14 ? 14 : 30);
    notifyListeners();
    await load();
  }

  Future<void> record(String recipeId) async {
    final ok = await command(() => _repository.recordRecipeView(recipeId));
    if (ok) await load();
  }

  Future<Recipe?> loadRecipe(String recipeId) =>
      guard(() => _repository.getRecipeById(recipeId));
}

class CookingHistoryViewModel extends LoadableViewModel {
  CookingHistoryViewModel(this._repository);
  final SmartPantryRepository _repository;
  List<CookingHistoryEntry> entries = [];

  /// Recipe IDs the signed-in user has completed at least once.
  /// This is derived from the user's persistent cooking_history records.
  final Set<String> cookedRecipeIds = {};

  bool isCooked(String recipeId) => cookedRecipeIds.contains(recipeId);

  Future<bool> recordCompleted(Recipe recipe) async {
    final ok = await command(() => _repository.recordCookingHistory(
          recipe.id,
          recipe.baseServings <= 0 ? 1 : recipe.baseServings,
        ));
    if (ok) {
      cookedRecipeIds.add(recipe.id);
      notifyListeners();
      await load();
    }
    return ok;
  }

  Future<void> load() async {
    final loaded = await guard(_repository.getCookingHistory);
    if (loaded != null) {
      entries = loaded;
      cookedRecipeIds
        ..clear()
        ..addAll(loaded.map((entry) => entry.recipeId));
      notifyListeners();
    }
  }
}

class HealthViewModel extends LoadableViewModel {
  HealthViewModel(this._repository);
  final SmartPantryRepository _repository;
  List<HealthRecord> records = [];
  int lastSyncImportedCount = 0;

  Future<void> load() async {
    final loaded = await guard(_repository.getHealthRecords);
    if (loaded != null) {
      records = loaded;
      notifyListeners();
    }
  }

  HealthRecord? latestToday(String type) {
    final now = DateTime.now();
    for (final record in records) {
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

  Future<bool> setConnection(bool enabled) async {
    if (!enabled) {
      final ok = await command(_repository.disconnectHealthConnect);
      if (ok) await load();
      return ok;
    }

    final synced = await guard(_repository.connectAndSyncHealth);
    if (synced == null) return false;
    lastSyncImportedCount = synced;
    await load();
    return true;
  }

  Future<bool> sync() async {
    // Sync uses existing Health Connect grants; it must not start a new
    // connection/permission flow for an already connected user.
    final synced = await guard(_repository.syncHealthConnect);
    if (synced == null) return false;
    lastSyncImportedCount = synced;
    await load();
    return true;
  }
}

class NotificationViewModel extends LoadableViewModel {
  NotificationViewModel(this._repository);
  final SmartPantryRepository _repository;
  List<PantryNotification> notifications = [];

  int get unreadCount =>
      notifications.where((notification) => !notification.isRead).length;

  Future<void> load({bool generate = true}) async {
    await LocalNotificationService.requestPermission();
    final loaded = await guard(
      () => _repository.getNotifications(generate: generate),
    );
    if (loaded != null) {
      notifications = loaded;
      notifyListeners();
      for (final notification in loaded) {
        await LocalNotificationService.showNewExpiryAlert(notification);
      }
    }
  }

  Future<void> markRead(String id) async {
    await command(() => _repository.markNotificationRead(id));
    await load(generate: false);
  }

  Future<void> markAllRead() async {
    await command(_repository.markAllNotificationsRead);
    await load(generate: false);
  }
}