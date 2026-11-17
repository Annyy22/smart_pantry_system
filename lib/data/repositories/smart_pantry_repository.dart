import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/services/authenticated_mutation_executor.dart';
import '../models/models.dart';
import '../services/health_connect_service.dart';
import '../services/local_db_service.dart';
import '../services/weather_service.dart';

class SmartPantryRepository {
  SmartPantryRepository(
    this._client, {
    WeatherService? weatherService,
    HealthConnectService? healthConnectService,
    LocalDbService? localDb,
  }) : _weatherService = weatherService ?? WeatherService(),
       _healthConnectService = healthConnectService ?? HealthConnectService(),
       _localDb = localDb ?? LocalDbService();

  final SupabaseClient _client;
  final WeatherService _weatherService;
  final HealthConnectService _healthConnectService;
  final LocalDbService _localDb;

  Profile? _cachedProfile;
  List<PantryItem>? _cachedPantryItems;
  List<Recipe>? _cachedRecipes;
  WeatherSnapshot? _cachedWeather;

  void clearMemoryCache() {
    _cachedProfile = null;
    _cachedPantryItems = null;
    _cachedRecipes = null;
    _cachedWeather = null;
  }

  /// Runs an authenticated Pantry mutation with one safe token refresh.
  /// The operation is retried only when the server explicitly rejects an
  /// expired JWT; refresh failures are surfaced instead of being swallowed.
  Future<T> _executeWithAuthRetry<T>(Future<T> Function() action) {
    const executor = AuthenticatedMutationExecutor();

    Future<bool> ensureFreshSession() async {
      final session = _client.auth.currentSession;
      if (session == null) return false;
      if (!session.isExpired) return true;

      final refreshed = await _client.auth.refreshSession();
      return refreshed.session != null;
    }

    Future<bool> refreshAfterJwtRejection() async {
      if (_client.auth.currentSession == null) return false;
      final refreshed = await _client.auth.refreshSession();
      return refreshed.session != null;
    }

    return executor.run<T>(
      ensureFreshSession: ensureFreshSession,
      refreshAfterJwtRejection: refreshAfterJwtRejection,
      action: action,
    );
  }

  String get _userId {
    final id = _client.auth.currentUser?.id;
    if (id == null) {
      throw const AuthException('Please sign in to continue.');
    }
    return id;
  }

  Future<Profile> getProfile([bool forceRefresh = false]) async {
    if (!forceRefresh && _cachedProfile != null) return _cachedProfile!;
    Profile resultProfile;
    final existing = await _client
        .from('profiles')
        .select()
        .eq('id', _userId)
        .maybeSingle();
    if (existing != null) {
      resultProfile = await _profileWithAvatar(existing);
    } else {
      final metadata = _client.auth.currentUser?.userMetadata ?? const {};
      final created = await _client
          .from('profiles')
          .insert({
            'id': _userId,
            'display_name': metadata['display_name'] ?? '',
            'username': metadata['display_name'] ?? '',
            'onboarding_completed': false,
            'preferences': {
              'goals': <String>[],
              'daily_meal_reminders': true,
              'onboarding_completed': false,
            },
          })
          .select()
          .single();
      resultProfile = Profile.fromJson(created);
    }
    _cachedProfile = resultProfile;
    return resultProfile;
  }

  Future<String> uploadAvatar(Uint8List bytes, String extension) async {
    if (bytes.length > 5 * 1024 * 1024)
      throw Exception('Choose a photo smaller than 5 MB.');
    final ext = extension.toLowerCase() == 'png' ? 'png' : 'jpg';
    final path = '$_userId/${DateTime.now().microsecondsSinceEpoch}.$ext';
    await _client.storage
        .from('avatars')
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            contentType: ext == 'png' ? 'image/png' : 'image/jpeg',
          ),
        );
    return path;
  }

  Future<Profile> _profileWithAvatar(Map<String, dynamic> row) async {
    final values = Map<String, dynamic>.from(row);
    final avatar = values['avatar_url'] as String?;
    if (avatar != null && avatar.isNotEmpty && !avatar.startsWith('http')) {
      values['preferences'] = {
        ...?values['preferences'] as Map<String, dynamic>?,
        'avatar_storage_path': avatar,
      };
      try {
        values['avatar_url'] = await _client.storage
            .from('avatars')
            .createSignedUrl(avatar, 3600);
      } catch (_) {
        values['avatar_url'] = null;
      }
    }
    return Profile.fromJson(values);
  }

  Future<Profile> saveProfile(Profile profile) async {
    final values = profile.toJson();
    final avatar = profile.avatarUrl;
    if (avatar != null && !avatar.startsWith('http')) {
      values['avatar_url'] = avatar;
      values['preferences'] = {
        ...values['preferences'] as Map<String, dynamic>,
        'avatar_storage_path': avatar,
      };
    } else if (profile.preferences['avatar_storage_path'] != null) {
      values['avatar_url'] = profile.preferences['avatar_storage_path'];
    }
    final result = await _client
        .from('profiles')
        .upsert(values)
        .select()
        .single();
    final updated = await _profileWithAvatar(result);
    _cachedProfile = updated;
    return updated;
  }

  Future<bool> isOnboardingComplete() async {
    try {
      // Do not use the app-wide profile cache here: it may belong to a
      // different account after sign-out/sign-in. Prefer an explicit nested
      // value when present, otherwise fall back to the dedicated column.
      final row = await _client
          .from('profiles')
          .select('onboarding_completed, preferences')
          .eq('id', _userId)
          .maybeSingle();
      if (row == null) return false;
      final preferences = row['preferences'];
      if (preferences is Map &&
          preferences.containsKey('onboarding_completed')) {
        return preferences['onboarding_completed'] == true;
      }
      return row['onboarding_completed'] == true;
    } catch (_) {
      return false;
    }
  }

  Future<Profile> completeOnboarding(Profile profile) async {
    final values = profile.toJson();
    final preferences = Map<String, dynamic>.from(
      values['preferences'] as Map<String, dynamic>? ?? const {},
    );
    // Keep both persisted onboarding flags synchronized after setup or skip.
    preferences['onboarding_completed'] = true;
    values['preferences'] = preferences;
    values['onboarding_completed'] = true;
    final result = await _client
        .from('profiles')
        .upsert(values)
        .select()
        .single();
    final updated = Profile.fromJson(result);
    _cachedProfile = updated;
    return updated;
  }

  Future<String> ensureDefaultPantry() async {
    try {
      final existing = await _client
          .from('pantries')
          .select('id')
          .eq('user_id', _userId)
          .limit(1)
          .maybeSingle();
      if (existing != null && existing['id'] != null) {
        return existing['id'] as String;
      }
      final created = await _client
          .from('pantries')
          .insert({'user_id': _userId, 'name': 'My Pantry'})
          .select('id')
          .single();
      return created['id'] as String;
    } catch (_) {
      return _userId;
    }
  }

  Future<List<PantryItem>> getPantryItems([bool forceRefresh = false]) async {
    if (!forceRefresh && _cachedPantryItems != null) {
      return _cachedPantryItems!;
    }
    List<PantryItem> items;
    try {
      int warningDays = 7;
      try {
        final profile = await getProfile();
        warningDays = profile.expiryWarningDays;
      } catch (_) {
        // Fall back to default warning days if profile fetch fails.
      }

      final pantryId = await ensureDefaultPantry();

      List<dynamic> data;
      try {
        data = await _client
            .from('pantry_items')
            .select()
            .or('user_id.eq.$_userId,pantry_id.eq.$pantryId');
      } catch (_) {
        data = await _client
            .from('pantry_items')
            .select()
            .eq('user_id', _userId);
      }

      items = <PantryItem>[];
      var parseErrors = 0;
      for (final row in data) {
        try {
          final values = Map<String, dynamic>.from(row as Map);
          final expiry = _effectiveExpiry(values);
          final quantity = (values['quantity'] as num?)?.toDouble() ?? 0;
          final threshold =
              (values['low_stock_threshold'] as num?)?.toDouble() ?? 0;
          values['expiry_status'] = _expiryStatus(
            expiry,
            warningDays,
          );
          values['is_low_stock'] = threshold > 0 && quantity <= threshold;
          if (expiry != null) {
            values['expires_at'] ??= expiry.toUtc().toIso8601String();
          }
          items.add(PantryItem.fromJson(values));
        } catch (e, st) {
          parseErrors++;
          debugPrint('PantryItem row parse error: $e\n$st');
          continue;
        }
      }
      // Do not silently present a false "empty pantry" when Supabase returned
      // rows but every row failed model conversion. The view model will surface
      // this message in the Pantry error state, with a retry action.
      if (data.isNotEmpty && items.isEmpty && parseErrors > 0) {
        throw const FormatException(
          'Pantry records were returned, but none could be displayed. '
          'Refresh the Pantry and check the database column format.',
        );
      }

      items.sort((a, b) {
        if (a.expiryDate == null && b.expiryDate == null) return 0;
        if (a.expiryDate == null) return 1;
        if (b.expiryDate == null) return -1;
        return a.expiryDate!.compareTo(b.expiryDate!);
      });
      _cachedPantryItems = items;
    } catch (remoteError, stackTrace) {
      // Offline cache is optional: a local SQLite/plugin failure must not
      // replace the original Supabase error or crash the Pantry screen.
      try {
        final cached = await _localDb.getPantryItems().timeout(
              const Duration(seconds: 2),
            );
        if (cached.isNotEmpty) {
          _cachedPantryItems = cached;
          return cached;
        }
      } catch (_) {
        // Continue with the original remote error below.
      }
      Error.throwWithStackTrace(remoteError, stackTrace);
    }

    // The remote result is authoritative. Cache it best-effort so local DB
    // latency or errors never block returning pantry items to the caller.
    unawaited(_localDb.savePantryItems(items).catchError((_) {}));
    return items;
  }
  DateTime? _effectiveExpiry(Map<String, dynamic> row) {
    final exact = row['expires_at'];
    if (exact != null) return DateTime.tryParse(exact.toString())?.toLocal();
    final legacy = row['expiry_date'];
    if (legacy == null) return null;
    final parsed = DateTime.tryParse(legacy.toString())?.toLocal();
    if (parsed == null) return null;
    return DateTime(parsed.year, parsed.month, parsed.day, 23, 59, 59);
  }

  String _expiryStatus(DateTime? expiry, int warningDays) {
    if (expiry == null) return 'unknown';
    final now = DateTime.now();
    if (expiry.isBefore(now)) return 'expired';
    if (expiry.difference(now) <= Duration(days: warningDays)) {
      return 'expiring_soon';
    }
    return 'fresh';
  }

  Future<Map<String, dynamic>> _insertPantryMutation(
    Map<String, dynamic> mutation,
  ) async {
    try {
      return await _client
          .from('pantry_items')
          .insert(mutation)
          .select()
          .single();
    } on PostgrestException catch (error) {
      if (!_isTimestampColumnMissing(error)) rethrow;
      final legacy = Map<String, dynamic>.from(mutation)
        ..remove('purchased_at')
        ..remove('expires_at');
      return await _client
          .from('pantry_items')
          .insert(legacy)
          .select()
          .single();
    }
  }

  Future<Map<String, dynamic>> _updatePantryMutation(
    String id,
    Map<String, dynamic> mutation,
  ) async {
    try {
      return await _client
          .from('pantry_items')
          .update(mutation)
          .eq('id', id)
          .eq('user_id', _userId)
          .select()
          .single();
    } on PostgrestException catch (error) {
      if (!_isTimestampColumnMissing(error)) rethrow;
      final legacy = Map<String, dynamic>.from(mutation)
        ..remove('purchased_at')
        ..remove('expires_at');
      return await _client
          .from('pantry_items')
          .update(legacy)
          .eq('id', id)
          .eq('user_id', _userId)
          .select()
          .single();
    }
  }

  bool _isTimestampColumnMissing(PostgrestException error) {
    final message = error.message.toLowerCase();
    return (error.code == '42703' || error.code == 'PGRST204') &&
        (message.contains('purchased_at') || message.contains('expires_at'));
  }

  Future<void> addPantryItem(PantryItem item) async {
    await _executeWithAuthRetry(() async {
      final pantryId = await ensureDefaultPantry();
      final mutation = item.toMutation(_userId, pantryId)..remove('updated_at');
      mutation['ingredient_id'] ??= await _tryResolveIngredientId(item.name);
      final created = await _insertPantryMutation(mutation);
      final newItem = PantryItem.fromJson(created);
      // Supabase is authoritative. A local SQLite cache failure must not make
      // a successfully created Pantry item look like a failed save.
      unawaited(_localDb.upsertPantryItem(newItem).catchError((_) {}));
      if (_cachedPantryItems != null) {
        _cachedPantryItems = [..._cachedPantryItems!, newItem];
      } else {
        _cachedPantryItems = [newItem];
      }
    });
  }

  Future<void> updatePantryItem(PantryItem item) async {
    await _executeWithAuthRetry(() async {
      final pantryId = item.pantryId ?? await ensureDefaultPantry();
      final mutation = item.toMutation(_userId, pantryId);
      mutation['ingredient_id'] ??= await _tryResolveIngredientId(item.name);
      final updated = await _updatePantryMutation(item.id, mutation);
      final updatedItem = PantryItem.fromJson(updated);
      // A local cache failure must not turn a successful remote update into
      // an apparent Pantry save failure.
      unawaited(_localDb.upsertPantryItem(updatedItem).catchError((_) {}));
      if (_cachedPantryItems != null) {
        _cachedPantryItems = _cachedPantryItems!
            .map((i) => i.id == item.id ? updatedItem : i)
            .toList();
      }
    });
  }

  Future<int> deleteExpiredPantryItems() async {
    final items = await getPantryItems();
    final expired = items
        .where((item) => item.expiryStatus == ExpiryStatus.expired)
        .toList();
    for (final item in expired) {
      await deletePantryItem(item.id);
    }
    return expired.length;
  }

  Future<void> deletePantryItem(String id) async {
    await _executeWithAuthRetry(() async {
      final deletedRows = await _client
          .from('pantry_items')
          .delete()
          .eq('id', id)
          .eq('user_id', _userId)
          .select('id');
      if (deletedRows.isEmpty) {
        throw StateError(
          'Pantry item $id was not deleted. It may no longer exist or may not belong to the signed-in user.',
        );
      }
      if (_cachedPantryItems != null) {
        _cachedPantryItems =
            _cachedPantryItems!.where((item) => item.id != id).toList();
      }
      await _localDb.deletePantryItem(id);
    });
  }

  Future<String?> _tryResolveIngredientId(String name) async {
    try {
      return await _resolveIngredientId(name);
    } catch (_) {
      return null;
    }
  }

  Future<String?> _resolveIngredientId(String name) async {
    final cleaned = name.trim().toLowerCase();
    if (cleaned.isEmpty) return null;
    final exact = await _client
        .from('ingredients')
        .select('id')
        .ilike('name', cleaned)
        .limit(1)
        .maybeSingle();
    if (exact != null) return exact['id'] as String;

    final fuzzy = await _client
        .from('ingredients')
        .select('id, name')
        .or('name.ilike.%$cleaned%,aliases.cs.{"$cleaned"}')
        .limit(1)
        .maybeSingle();
    return fuzzy?['id'] as String?;
  }

  Future<List<RecognizedPantryIngredient>> recognizeIngredient(
    Uint8List bytes,
    String mimeType,
  ) async {
    if (bytes.isEmpty) {
      throw const FormatException('The selected photo is empty. Choose another photo.');
    }

    // Gemini image analysis can take longer than a normal database request,
    // especially on a cold Edge Function start. Eight seconds caused valid
    // photos to be reported as "no food detected" when the request timed out.
    final response = await _executeWithAuthRetry(
      () => _client.functions.invoke(
        'recognize-ingredients',
        body: {
          'mimeType': mimeType,
          'imageBase64': base64Encode(bytes),
        },
      ),
    ).timeout(
      const Duration(seconds: 50),
      onTimeout: () => throw TimeoutException(
        'Food recognition is taking longer than expected. Please try again.',
      ),
    );

    final rawData = response.data;
    final data = rawData is Map
        ? Map<String, dynamic>.from(rawData)
        : <String, dynamic>{};

    if (response.status < 200 || response.status >= 300) {
      final message = data['error']?.toString();
      throw Exception(
        message?.isNotEmpty == true
            ? message
            : 'The food recognition service failed (HTTP ${response.status}). Please try again.',
      );
    }

    final rawIngredients = data['ingredients'];
    if (rawIngredients is! List) {
      throw const FormatException(
        'The recognition service returned an invalid result. Please try again.',
      );
    }

    final ingredients = rawIngredients
        .whereType<String>()
        .map((name) => name.trim())
        .where((name) => name.isNotEmpty)
        .toSet()
        .toList(growable: false);
    final rawDetails = data['ingredientDetails'];
    final detailsByName = <String, RecognizedPantryIngredient>{};
    if (rawDetails is List) {
      for (final raw in rawDetails) {
        if (raw is! Map || raw['name'] is! String) continue;
        final name = (raw['name'] as String).trim();
        final quantity = raw['estimated_quantity'];
        final unit = raw['unit']?.toString().trim();
        if (name.isEmpty) continue;
        detailsByName[name.toLowerCase()] = RecognizedPantryIngredient(
          name: name,
          estimatedQuantity: quantity is num && quantity > 0
              ? quantity.toDouble()
              : null,
          unit: unit == null || unit.isEmpty ? null : unit,
          category: raw['category']?.toString(),
          packageInfo: raw['package_info']?.toString(),
        );
      }
    }

    // Preserve every recognized name even if the vision provider cannot
    // confidently estimate its count. The user can review/edit that default.
    return ingredients
        .map((name) => detailsByName[name.toLowerCase()] ??
            RecognizedPantryIngredient(name: name))
        .toList(growable: false);
  }

  Future<List<ShoppingItem>> getShoppingItems() async {
    final lists = await _client
        .from('shopping_lists')
        .select('id')
        .eq('user_id', _userId)
        .order('created_at', ascending: false);
    final listIds = lists.map((row) => row['id'] as String).toList();
    if (listIds.isEmpty) return [];

    try {
      final data = await _client
          .from('shopping_list_items')
          .select('*, recipes(title)')
          .inFilter('shopping_list_id', listIds)
          .order('is_purchased')
          .order('created_at', ascending: false);
      return data.map(ShoppingItem.fromJson).toList();
    } on PostgrestException catch (error) {
      if (error.code != '42703' && error.code != 'PGRST200') rethrow;
      final data = await _client
          .from('shopping_list_items')
          .select()
          .inFilter('shopping_list_id', listIds)
          .order('is_purchased')
          .order('created_at', ascending: false);
      return data.map(ShoppingItem.fromJson).toList();
    }
  }

  Future<String> ensureActiveShoppingList() async {
    final existing = await _client
        .from('shopping_lists')
        .select('id')
        .eq('user_id', _userId)
        .eq('status', 'active')
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();
    if (existing != null) return existing['id'] as String;

    final created = await _client
        .from('shopping_lists')
        .insert({
          'user_id': _userId,
          'name': 'My Shopping List',
          'status': 'active',
        })
        .select('id')
        .single();
    return created['id'] as String;
  }

  Future<void> addShoppingItem({
    required String name,
    required double quantity,
    required String unit,
    String source = 'manual',
    String? recipeId,
  }) async {
    final listId = await ensureActiveShoppingList();
    final ingredientId = await _tryResolveIngredientId(name);
    await _client.from('shopping_list_items').insert({
      'shopping_list_id': listId,
      'ingredient_id': ingredientId,
      'item_name': name.trim(),
      'quantity': quantity,
      'unit': unit.trim(),
      'source': source,
      if (recipeId != null) 'recipe_id': recipeId,
    });
  }

  Future<void> updateShoppingItem(ShoppingItem item) => _client
      .from('shopping_list_items')
      .update({
        'item_name': item.name.trim(),
        'quantity': item.quantity,
        'unit': item.unit.trim(),
        'is_purchased': item.isPurchased,
        'purchased_at': item.isPurchased
            ? (item.purchasedAt ?? DateTime.now()).toUtc().toIso8601String()
            : null,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      })
      .eq('id', item.id);

  Future<void> deleteShoppingItem(String id) =>
      _client.from('shopping_list_items').delete().eq('id', id);

  Future<void> completeShoppingItems(List<String> ids) async {
    if (ids.isEmpty) return;
    await _client
        .from('shopping_list_items')
        .update({
          'is_purchased': true,
          'purchased_at': DateTime.now().toUtc().toIso8601String(),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .inFilter('id', ids);
  }

  Future<void> deleteShoppingItems(List<String> ids) async {
    if (ids.isEmpty) return;
    await _client.from('shopping_list_items').delete().inFilter('id', ids);
  }

  Future<List<Recipe>> searchCookByIngredients(List<String> ingredients) async {
    final selected = ingredients
        .map((value) => value.trim().toLowerCase())
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList();

    if (selected.isEmpty) return [];

    final rpcResult = await _client
        .rpc(
          'search_cook_by_ingredients',
          params: {
            'p_ingredients': selected,
            'p_limit': 60,
          },
        )
        .timeout(const Duration(seconds: 7));

    final ids = (rpcResult as List)
        .map((row) {
          if (row is Map) return row['id']?.toString();
          return row?.toString();
        })
        .whereType<String>()
        .where((id) => id.isNotEmpty)
        .toList();

    if (ids.isEmpty) return [];

    final data = await _client
        .from('recipes')
        .select('''
      *, recipe_ingredients(
        quantity, unit, preparation_note, is_optional,
        ingredients(name)
      )
    ''')
        .inFilter('id', ids)
        .order('title')
        .limit(60);

    return data
        .map(Recipe.fromJson)
        .where((recipe) => recipe.instructions.isNotEmpty)
        .toList();
  }

  Future<List<Recipe>> getRecipes([bool forceRefresh = false]) async {
    if (!forceRefresh && _cachedRecipes != null && _cachedRecipes!.isNotEmpty) {
      return _cachedRecipes!;
    }
    const pageSize = 1000;
    final recipes = <Recipe>[];

    for (var from = 0;; from += pageSize) {
      final data = await _client
          .from('recipes')
          .select('''
        *, recipe_ingredients(
          quantity, unit, preparation_note, is_optional,
          ingredients(name)
        )
      ''')
          .eq('is_active', true)
          .order('title')
          .range(from, from + pageSize - 1);

      recipes.addAll(
        data
            .map(Recipe.fromJson)
            .where((recipe) => recipe.instructions.isNotEmpty),
      );

      if (data.length < pageSize) break;
    }

    final actions = await getRecipeActions();
    final existingIds = recipes.map((r) => r.id).toSet();
    final oldIds = actions
        .map((a) => a['recipe_id'] as String)
        .where((id) => !existingIds.contains(id))
        .toList();
    if (oldIds.isNotEmpty) {
      final archived = await _client
          .from('recipes')
          .select(
            '*, recipe_ingredients(quantity, unit, preparation_note, ingredients(name))',
          )
          .inFilter('id', oldIds);
      recipes.addAll(archived.map(Recipe.fromJson));
    }
    _cachedRecipes = recipes;
    return recipes;
  }

  Future<Recipe> getRecipeById(String id) async {
    final data = await _client
        .from('recipes')
        .select('''
      *, recipe_ingredients(
        quantity, unit, preparation_note, is_optional,
        ingredients(name)
      )
    ''')
        .eq('id', id)
        .single();
    return Recipe.fromJson(data);
  }

  Future<void> recordRecipeView(String recipeId) async {
    final cutoff = DateTime.now()
        .toUtc()
        .subtract(const Duration(days: 30))
        .toIso8601String();

    try {
      await _client
          .from('recipe_view_history')
          .delete()
          .eq('user_id', _userId)
          .lt('viewed_at', cutoff);

      await _client.from('recipe_view_history').upsert(
        {
          'user_id': _userId,
          'recipe_id': recipeId,
          'viewed_at': DateTime.now().toUtc().toIso8601String(),
        },
        onConflict: 'user_id,recipe_id',
      );
    } on PostgrestException catch (error) {
      if (error.code == '42P01' || error.code == 'PGRST205') return;
      rethrow;
    }
  }

  Future<List<RecipeViewHistoryEntry>> getRecentRecipeViews({
    int days = 7,
  }) async {
    final safeDays = days <= 7 ? 7 : (days <= 14 ? 14 : 30);
    final cutoff = DateTime.now()
        .toUtc()
        .subtract(Duration(days: safeDays))
        .toIso8601String();

    try {
      final data = await _client
          .from('recipe_view_history')
          .select('recipe_id, viewed_at, recipes(title, image_url)')
          .eq('user_id', _userId)
          .gte('viewed_at', cutoff)
          .order('viewed_at', ascending: false)
          .limit(100);
      return data.map(RecipeViewHistoryEntry.fromJson).toList();
    } on PostgrestException catch (error) {
      if (error.code == '42P01' ||
          error.code == '42703' ||
          error.code == 'PGRST200' ||
          error.code == 'PGRST205') {
        return [];
      }
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> getRecipeActions() async {
    try {
      final data = await _client
          .from('recipe_user_actions')
          .select('recipe_id, is_liked, is_saved, updated_at')
          .eq('user_id', _userId);
      return data.map((row) => Map<String, dynamic>.from(row)).toList();
    } on PostgrestException catch (error) {
      if (error.code == '42P01' || error.code == 'PGRST205') return [];
      rethrow;
    }
  }

  Future<void> setRecipeAction(
    String recipeId, {
    bool? liked,
    bool? saved,
  }) async {
    final existing = await _client
        .from('recipe_user_actions')
        .select('is_liked, is_saved')
        .eq('user_id', _userId)
        .eq('recipe_id', recipeId)
        .maybeSingle();

    final nextLiked = liked ?? (existing?['is_liked'] as bool? ?? false);
    final nextSaved = saved ?? (existing?['is_saved'] as bool? ?? false);
    if (!nextLiked && !nextSaved) {
      await _client
          .from('recipe_user_actions')
          .delete()
          .eq('user_id', _userId)
          .eq('recipe_id', recipeId);
      return;
    }

    await _client.from('recipe_user_actions').upsert({
      'user_id': _userId,
      'recipe_id': recipeId,
      'is_liked': nextLiked,
      'is_saved': nextSaved,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'user_id,recipe_id');
  }

  Future<void> saveRecommendationInsights(
    Map<String, RecommendationInsight> insights,
  ) async {
    await _client.from('recommendations').delete().eq('user_id', _userId);
    final ordered = insights.entries.toList()
      ..sort((a, b) => b.value.score.compareTo(a.value.score));
    if (ordered.isEmpty) return;

    // The recipe catalogue can contain many thousands of rows. Persist only
    // the highest-ranked recommendations; the complete catalogue remains
    // available locally for browsing, searching and ingredient matching.
    final persisted = ordered.take(200).toList();

    await _client.from('recommendations').insert([
      for (var index = 0; index < persisted.length; index++)
        {
          'user_id': _userId,
          'recipe_id': persisted[index].key,
          'rank_position': index + 1,
          'match_score': persisted[index].value.score,
          'explanation': persisted[index].value.reasons.join('. '),
          'factors': {
            'pantry_match': persisted[index].value.pantryMatch,
            'available_ingredients':
                persisted[index].value.availableIngredientCount,
            'required_ingredients':
                persisted[index].value.requiredIngredientCount,
          },
        },
    ]);
  }

  Future<String> confirmCooking(
    String recipeId,
    double servings, {
    bool originalQuantities = false,
    Recipe? recipe,
  }) async {
    try {
      final result = await _client
          .rpc(
            originalQuantities
                ? 'record_source_recipe_cooking'
                : 'confirm_cooking',
            params: {'p_recipe_id': recipeId, 'p_servings': servings},
          )
          .timeout(const Duration(seconds: 5));
      return result.toString();
    } catch (_) {
      return _confirmCookingClientFallback(
        recipeId,
        servings,
        originalQuantities: originalQuantities,
        recipe: recipe,
      );
    }
  }

  Future<String> _confirmCookingClientFallback(
    String recipeId,
    double servings, {
    required bool originalQuantities,
    Recipe? recipe,
  }) async {
    Recipe? targetRecipe = recipe;
    if (targetRecipe == null) {
      try {
        targetRecipe = await getRecipeById(recipeId);
      } catch (_) {}
    }

    if (!originalQuantities && targetRecipe != null) {
      try {
        final pantry = await getPantryItems();
        final scale = targetRecipe.baseServings <= 0
            ? 1.0
            : servings / targetRecipe.baseServings;

        for (final ingredient in targetRecipe.ingredients) {
          final req = ingredient.quantity * scale;
          if (req <= 0) continue;

          var remainingToDeduct = req;
          final normName = ingredient.name.trim().toLowerCase();

          for (final item in pantry) {
            if (remainingToDeduct <= 0) break;
            if (item.name.trim().toLowerCase() == normName) {
              if (item.quantity <= remainingToDeduct) {
                remainingToDeduct -= item.quantity;
                await deletePantryItem(item.id);
              } else {
                await updatePantryItem(
                  PantryItem(
                    id: item.id,
                    name: item.name,
                    quantity: item.quantity - remainingToDeduct,
                    unit: item.unit,
                    purchaseDate: item.purchaseDate,
                    expiryDate: item.expiryDate,
                    category: item.category,
                    brand: item.brand,
                    remark: item.remark,
                    lowStockThreshold: item.lowStockThreshold,
                    source: item.source,
                  ),
                );
                remainingToDeduct = 0;
              }
            }
          }
        }
      } catch (_) {
        // Fallthrough if offline
      }
    }

    try {
      await _client.from('cooking_history').insert({
        'user_id': _userId,
        'recipe_id': recipeId,
        'selected_servings': servings,
        'status': 'confirmed',
        'confirmed_at': DateTime.now().toIso8601String(),
      });
    } catch (_) {
      // Ignore if history table not available
    }

    return 'cooked';
  }

  Future<int> generateRecipeShoppingList(
    String recipeId,
    double servings, {
    Recipe? recipe,
  }) async {
    try {
      final result = await _client
          .rpc(
            'generate_recipe_shopping_list',
            params: {'p_recipe_id': recipeId, 'p_servings': servings},
          )
          .timeout(const Duration(seconds: 5));
      return (result as num).toInt();
    } catch (_) {
      return _generateRecipeShoppingListWithoutRecipeColumn(
        recipeId,
        servings,
        recipe: recipe,
      );
    }
  }

  Future<int> _generateRecipeShoppingListWithoutRecipeColumn(
    String recipeId,
    double servings, {
    Recipe? recipe,
  }) async {
    Recipe? targetRecipe = recipe;
    if (targetRecipe == null) {
      try {
        targetRecipe = await getRecipeById(recipeId);
      } catch (_) {
        return 0;
      }
    }

    final pantry = await getPantryItems();
    final shopping = await getShoppingItems();
    final factor = targetRecipe.baseServings <= 0
        ? 1.0
        : servings / targetRecipe.baseServings;
    var count = 0;

    for (final ingredient in targetRecipe.ingredients) {
      final normalizedName = ingredient.name.trim().toLowerCase();
      final normalizedUnit = ingredient.unit.trim().toLowerCase();
      final required = ingredient.quantity * factor;
      final available = pantry
          .where(
            (item) =>
                item.name.trim().toLowerCase() == normalizedName &&
                (item.unit.trim().toLowerCase() == normalizedUnit ||
                    item.unit.isEmpty ||
                    ingredient.unit.isEmpty),
          )
          .fold<double>(0, (sum, item) => sum + item.quantity);
      final missing = (required - available)
          .clamp(0, double.infinity)
          .toDouble();

      ShoppingItem? existing;
      for (final item in shopping) {
        if (!item.isPurchased &&
            item.name.trim().toLowerCase() == normalizedName) {
          existing = item;
          break;
        }
      }

      if (missing > 0) {
        count += 1;
        if (existing == null) {
          await addShoppingItem(
            name: ingredient.name,
            quantity: missing,
            unit: ingredient.unit.isEmpty ? 'pcs' : ingredient.unit,
            recipeId: targetRecipe.id,
            source: 'recipe',
          );
        } else {
          await updateShoppingItem(
            ShoppingItem(
              id: existing.id,
              name: ingredient.name,
              quantity: missing,
              unit: ingredient.unit.isEmpty ? existing.unit : ingredient.unit,
              isPurchased: false,
              recipeId: targetRecipe.id,
              source: 'recipe',
            ),
          );
        }
      } else if (existing != null) {
        await deleteShoppingItem(existing.id);
      }
    }

    return count;
  }

  Future<void> recordCookingHistory(String recipeId, double servings) async {
    await _client.from('cooking_history').insert({
      'user_id': _userId,
      'recipe_id': recipeId,
      'selected_servings': servings,
      'status': 'confirmed',
      'confirmed_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<List<CookingHistoryEntry>> getCookingHistory() async {
    try {
      final data = await _client
          .from('cooking_history')
          .select('*, recipes(title, image_url)')
          .eq('user_id', _userId)
          .order('confirmed_at', ascending: false)
          .limit(100);
      return data.map(CookingHistoryEntry.fromJson).toList();
    } on PostgrestException catch (error) {
      if (error.code == '42P01' ||
          error.code == '42703' ||
          error.code == 'PGRST200') {
        return [];
      }
      rethrow;
    }
  }

  Future<List<HealthRecord>> getHealthRecords() async {
    final data = await _client
        .from('health_records')
        .select()
        .eq('user_id', _userId)
        .order('recorded_at', ascending: false);
    return data.map(HealthRecord.fromJson).toList();
  }

  Future<void> deleteHealthRecord(String id) => _client
      .from('health_records')
      .delete()
      .eq('id', id)
      .eq('user_id', _userId);

  Future<void> setHealthConnectEnabled(bool enabled) async {
    await _client
        .from('profiles')
        .update({
          'health_connect_enabled': enabled,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', _userId);
    await _client.from('health_connections').upsert({
      'user_id': _userId,
      'provider': 'health_connect',
      'status': enabled ? 'connected' : 'disconnected',
      'connected_at': enabled ? DateTime.now().toUtc().toIso8601String() : null,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'user_id');
  }

  Future<int> connectAndSyncHealth() async {
    final granted = await _healthConnectService.requestAccess();
    if (!granted) {
      await setHealthConnectEnabled(false);
      final missing = await _healthConnectService.missingRequiredMetrics();
      throw Exception(
        missing.isEmpty
            ? 'Health Connect permissions were not granted.'
            : 'Allow all four Health Connect permissions to continue: ${missing.join(', ')}.',
      );
    }
    await setHealthConnectEnabled(true);
    return _syncHealthData();
  }

  /// Sync also checks for missing metric permissions. Health Connect can
  /// grant Steps while withholding Heart Rate, Sleep or Active Calories, so
  /// ask for any missing read permissions here without showing a Reconnect
  /// control or resetting the existing connection.
  Future<int> syncHealthConnect() async {
    final granted = await _healthConnectService.requestAccess();
    if (!granted) {
      final missing = await _healthConnectService.missingRequiredMetrics();
      throw Exception(
        missing.isEmpty
            ? 'Health Connect permissions are unavailable. Open Health Connect settings and check access.'
            : 'Some required Health Connect permissions are missing: ${missing.join(', ')}. Allow all four metrics, then sync again.',
      );
    }
    return _syncHealthData();
  }

  Future<int> _syncHealthData() async {
    final imports = await _healthConnectService.readCurrentDay();
    if (imports.isNotEmpty) {
      final localNow = DateTime.now();
      final localDayStart = DateTime(
        localNow.year,
        localNow.month,
        localNow.day,
      );
      final localNextDayStart = DateTime(
        localNow.year,
        localNow.month,
        localNow.day + 1,
      );
      final startOfDay = localDayStart.toUtc();
      final startOfNextDay = localNextDayStart.toUtc();
      // Replace only the metric types returned by this sync. If a wearable
      // has no heart-rate/sleep sample in this window, do not erase a valid
      // previously imported value for that metric.
      for (final record in imports) {
        await _client
            .from('health_records')
            .delete()
            .eq('user_id', _userId)
            .eq('source', 'health_connect')
            .eq('record_type', record.type)
            .gte('recorded_at', startOfDay.toIso8601String())
            .lt('recorded_at', startOfNextDay.toIso8601String());
        await _client.from('health_records').insert({
          'user_id': _userId,
          'record_type': record.type,
          'value': record.value,
          'unit': record.unit,
          'source': 'health_connect',
          'recorded_at': record.recordedAt.toIso8601String(),
          'metadata': {
            'sync_window': 'local_calendar_day',
            'local_day': '${localDayStart.year.toString().padLeft(4, '0')}-${localDayStart.month.toString().padLeft(2, '0')}-${localDayStart.day.toString().padLeft(2, '0')}',
            'source_names': record.sourceNames,
            'sample_count': record.sampleCount,
          },
        });
      }
    }
    await _client
        .from('health_connections')
        .update({
          'granted_permissions': [
            'steps',
            'active_energy_burned',
            'heart_rate',
            'sleep',
          ],
          'last_synced_at': DateTime.now().toUtc().toIso8601String(),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('user_id', _userId);
    return imports.length;
  }

  Future<void> disconnectHealthConnect() async {
    // Disconnecting returns the Health dashboard to its default state. Clear
    // previously imported and legacy manual records so no stale activity is
    // displayed after the user disconnects.
    await setHealthConnectEnabled(false);
    await _client
        .from('health_records')
        .delete()
        .eq('user_id', _userId);
    // Revoking OS permission is best-effort: the app-level connection is
    // already disabled and the imported history has been cleared.
    try {
      await _healthConnectService.disconnect();
    } catch (_) {}
  }

  Future<WeatherSnapshot?> getLatestWeather() async {
    if (_cachedWeather != null) return _cachedWeather;
    try {
      final data = await _client
          .from('weather_data')
          .select()
          .eq('user_id', _userId)
          .order('recorded_at', ascending: false)
          .limit(1)
          .maybeSingle();
      if (data != null) {
        _cachedWeather = WeatherSnapshot.fromJson(data);
      }
    } catch (_) {}
    return _cachedWeather;
  }

  Future<WeatherSnapshot?> refreshWeather() async {
    if (_cachedWeather != null) {
      final diff = DateTime.now().difference(_cachedWeather!.recordedAt);
      if (diff.inMinutes < 30) return _cachedWeather;
    }
    try {
      final current = await _weatherService.fetchCurrentWeather();
      if (current == null) return await getLatestWeather();
      final inserted = await _client
          .from('weather_data')
          .insert({
            'user_id': _userId,
            'location_name': current.locationName,
            'latitude': 3.1390,
            'longitude': 101.6869,
            'temperature_c': current.temperatureC,
            'humidity_percent': current.humidityPercent,
            'condition': current.condition,
            'recorded_at': current.recordedAt.toIso8601String(),
            'raw_data': {'provider': 'openweather'},
          })
          .select()
          .single();
      _cachedWeather = WeatherSnapshot.fromJson(inserted);
      return _cachedWeather;
    } catch (_) {
      return getLatestWeather();
    }
  }

  Future<List<PantryNotification>> getNotifications({
    bool generate = true,
  }) async {
    if (generate) await _client.rpc('sync_expiry_notifications');
    final data = await _client
        .from('notifications')
        .select()
        .eq('user_id', _userId)
        .order('created_at', ascending: false)
        .limit(100);
    return data.map(PantryNotification.fromJson).toList();
  }

  Future<void> markNotificationRead(String id) => _client
      .from('notifications')
      .update({'is_read': true})
      .eq('id', id)
      .eq('user_id', _userId);

  Future<void> markAllNotificationsRead() => _client
      .from('notifications')
      .update({'is_read': true})
      .eq('user_id', _userId)
      .eq('is_read', false);
}