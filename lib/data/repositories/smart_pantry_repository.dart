import 'dart:convert';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';

class SmartPantryRepository {
  SmartPantryRepository(this._client);
  final SupabaseClient _client;

  String get _userId {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw const AuthException('Please sign in again.');
    return id;
  }

  Future<Profile> getProfile() async {
    final existing = await _client
        .from('profiles')
        .select()
        .eq('id', _userId)
        .maybeSingle();
    if (existing != null) return Profile.fromJson(existing);
    final metadata = _client.auth.currentUser?.userMetadata ?? const {};
    final created = await _client
        .from('profiles')
        .insert({
          'id': _userId,
          'display_name': metadata['display_name'] ?? '',
          'username': metadata['display_name'] ?? '',
        })
        .select()
        .single();
    return Profile.fromJson(created);
  }

  Future<Profile> saveProfile(Profile profile) async {
    final result = await _client
        .from('profiles')
        .upsert(profile.toJson())
        .select()
        .single();
    return Profile.fromJson(result);
  }

  Future<String> ensureDefaultPantry() async {
    final existing = await _client
        .from('pantries')
        .select('id')
        .eq('user_id', _userId)
        .order('created_at')
        .limit(1)
        .maybeSingle();
    if (existing != null) return existing['id'] as String;
    final created = await _client
        .from('pantries')
        .insert({'user_id': _userId, 'name': 'My Pantry'})
        .select('id')
        .single();
    return created['id'] as String;
  }

  Future<List<PantryItem>> getPantryItems() async {
    final data = await _client
        .from('pantry_items_with_status')
        .select()
        .eq('user_id', _userId)
        .order('expiry_date', ascending: true, nullsFirst: false);
    return data.map(PantryItem.fromJson).toList();
  }

  Future<void> addPantryItem(PantryItem item) async {
    final pantryId = await ensureDefaultPantry();
    await _client
        .from('pantry_items')
        .insert(item.toMutation(_userId, pantryId)..remove('updated_at'));
  }

  Future<void> updatePantryItem(PantryItem item) async {
    final pantryId = item.pantryId ?? await ensureDefaultPantry();
    await _client
        .from('pantry_items')
        .update(item.toMutation(_userId, pantryId))
        .eq('id', item.id)
        .eq('user_id', _userId);
  }

  Future<void> deletePantryItem(String id) => _client
      .from('pantry_items')
      .delete()
      .eq('id', id)
      .eq('user_id', _userId);

  Future<String> recognizeIngredient(Uint8List bytes, String mimeType) async {
    final response = await _client.functions.invoke(
      'recognize-ingredients',
      body: {
        'mimeType': mimeType,
        'imageBase64': base64Encode(bytes),
      },
    );
    if (response.status < 200 || response.status >= 300) {
      throw Exception('Ingredient recognition is not configured yet. Enter the item manually.');
    }
    final data = Map<String, dynamic>.from(response.data as Map);
    final ingredients = List<String>.from(data['ingredients'] ?? const []);
    if (ingredients.isEmpty) {
      throw Exception('No ingredient was recognised. Enter the item manually.');
    }
    return ingredients.first;
  }

  Future<List<ShoppingItem>> getShoppingItems() async {
    final data = await _client
        .from('shopping_list')
        .select()
        .eq('user_id', _userId)
        .order('is_purchased')
        .order('created_at', ascending: false);
    return data.map(ShoppingItem.fromJson).toList();
  }

  Future<void> addShoppingItem({
    required String name,
    required double quantity,
    required String unit,
    String source = 'manual',
    String? recipeId,
  }) =>
      _client.from('shopping_list').insert({
        'user_id': _userId,
        'item_name': name.trim(),
        'quantity': quantity,
        'unit': unit.trim(),
        'source': source,
        'recipe_id': recipeId,
      });

  Future<void> updateShoppingItem(ShoppingItem item) => _client
      .from('shopping_list')
      .update({
        'item_name': item.name.trim(),
        'quantity': item.quantity,
        'unit': item.unit.trim(),
        'is_purchased': item.isPurchased,
        'purchased_at':
            item.isPurchased ? DateTime.now().toUtc().toIso8601String() : null,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      })
      .eq('id', item.id)
      .eq('user_id', _userId);

  Future<void> deleteShoppingItem(String id) => _client
      .from('shopping_list')
      .delete()
      .eq('id', id)
      .eq('user_id', _userId);

  Future<List<Recipe>> getRecipes() async {
    final data = await _client.from('recipes').select('''
      *, recipe_ingredients(
        quantity, unit, preparation_note, is_optional,
        ingredients(name)
      )
    ''').eq('is_active', true).order('title');
    return data.map(Recipe.fromJson).toList();
  }

  Future<String> confirmCooking(String recipeId, double servings) async {
    final result = await _client.rpc(
      'confirm_cooking',
      params: {'p_recipe_id': recipeId, 'p_servings': servings},
    );
    return result.toString();
  }

  Future<List<HealthRecord>> getHealthRecords() async {
    final data = await _client
        .from('health_records')
        .select()
        .eq('user_id', _userId)
        .order('recorded_at', ascending: false)
        .limit(100);
    return data.map(HealthRecord.fromJson).toList();
  }

  Future<void> addHealthRecord({
    required String type,
    required double value,
    required String unit,
  }) =>
      _client.from('health_records').insert({
        'user_id': _userId,
        'record_type': type,
        'value': value,
        'unit': unit,
        'source': 'manual',
        'recorded_at': DateTime.now().toUtc().toIso8601String(),
      });

  Future<void> deleteHealthRecord(String id) => _client
      .from('health_records')
      .delete()
      .eq('id', id)
      .eq('user_id', _userId);

  Future<void> setHealthConnectEnabled(bool enabled) async {
    await _client.from('profiles').update({
      'health_connect_enabled': enabled,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', _userId);
    await _client.from('health_connections').upsert({
      'user_id': _userId,
      'provider': 'health_connect',
      'status': enabled ? 'connected' : 'disconnected',
      'connected_at': enabled ? DateTime.now().toUtc().toIso8601String() : null,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'user_id');
  }
}
