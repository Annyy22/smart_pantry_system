import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../data/models/models.dart';
import '../data/repositories/auth_repository.dart';
import '../data/repositories/smart_pantry_repository.dart';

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
      error = exception.toString().replaceFirst('Exception: ', '');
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
      error = exception.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }
}

class AuthViewModel extends LoadableViewModel {
  AuthViewModel(this._repository);
  final AuthRepository _repository;

  Future<bool> signIn(String email, String password) =>
      command(() => _repository.signIn(email, password));

  Future<bool> signUp(String name, String email, String password) =>
      command(() => _repository.signUp(
            email: email,
            password: password,
            displayName: name,
          ));

  Future<bool> resetPassword(String email) =>
      command(() => _repository.sendPasswordReset(email));

  Future<void> signOut() => _repository.signOut();
}

class ProfileViewModel extends LoadableViewModel {
  ProfileViewModel(this._repository);
  final SmartPantryRepository _repository;
  Profile? profile;

  Future<void> load() async {
    final loaded = await guard(_repository.getProfile);
    if (loaded != null) profile = loaded;
  }

  Future<bool> save(Profile value) async {
    final saved = await guard(() => _repository.saveProfile(value));
    if (saved != null) profile = saved;
    return saved != null;
  }
}

class PantryViewModel extends LoadableViewModel {
  PantryViewModel(this._repository);
  final SmartPantryRepository _repository;
  List<PantryItem> items = [];
  String query = '';
  String statusFilter = 'all';

  List<PantryItem> get visibleItems => items.where((item) {
        final matchesText =
            item.name.toLowerCase().contains(query.toLowerCase());
        final matchesStatus = statusFilter == 'all' ||
            (statusFilter == 'fresh' && item.expiryStatus == ExpiryStatus.fresh) ||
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

  Future<void> load() async {
    final loaded = await guard(_repository.getPantryItems);
    if (loaded != null) items = loaded;
  }

  Future<bool> save(PantryItem item, {required bool isNew}) async {
    final succeeded = await command(() => isNew
        ? _repository.addPantryItem(item)
        : _repository.updatePantryItem(item));
    if (!succeeded) return false;
    await load();
    return true;
  }

  Future<void> delete(String id) async {
    await command(() => _repository.deletePantryItem(id));
    await load();
  }

  Future<String?> recognize(Uint8List bytes, String mimeType) =>
      guard(() => _repository.recognizeIngredient(bytes, mimeType));
}

class ShoppingViewModel extends LoadableViewModel {
  ShoppingViewModel(this._repository);
  final SmartPantryRepository _repository;
  List<ShoppingItem> items = [];

  int get remaining => items.where((item) => !item.isPurchased).length;

  Future<void> load() async {
    final loaded = await guard(_repository.getShoppingItems);
    if (loaded != null) items = loaded;
  }

  Future<bool> add(String name, double quantity, String unit) async {
    final succeeded = await command(() => _repository.addShoppingItem(
          name: name,
          quantity: quantity,
          unit: unit,
        ));
    if (!succeeded) return false;
    await load();
    return true;
  }

  Future<bool> edit(ShoppingItem item) async {
    final succeeded = await command(() => _repository.updateShoppingItem(item));
    if (!succeeded) return false;
    await load();
    return true;
  }

  Future<void> toggle(ShoppingItem item) async {
    await command(() => _repository.updateShoppingItem(ShoppingItem(
          id: item.id,
          name: item.name,
          quantity: item.quantity,
          unit: item.unit,
          isPurchased: !item.isPurchased,
          recipeId: item.recipeId,
          source: item.source,
        )));
    await load();
  }

  Future<void> delete(String id) async {
    await command(() => _repository.deleteShoppingItem(id));
    await load();
  }
}

class RecipeViewModel extends LoadableViewModel {
  RecipeViewModel(this._repository);
  final SmartPantryRepository _repository;
  List<Recipe> recipes = [];
  String query = '';
  String difficulty = 'all';

  List<Recipe> get visibleRecipes => recipes.where((recipe) {
        return recipe.title.toLowerCase().contains(query.toLowerCase()) &&
            (difficulty == 'all' || recipe.difficulty == difficulty);
      }).toList();

  void search(String value) {
    query = value;
    notifyListeners();
  }

  void setDifficulty(String value) {
    difficulty = value;
    notifyListeners();
  }

  Future<void> load() async {
    final loaded = await guard(_repository.getRecipes);
    if (loaded != null) recipes = loaded;
  }

  Future<bool> confirmCooking(Recipe recipe, double servings) async {
    final result =
        await guard(() => _repository.confirmCooking(recipe.id, servings));
    return result != null;
  }
}

class HealthViewModel extends LoadableViewModel {
  HealthViewModel(this._repository);
  final SmartPantryRepository _repository;
  List<HealthRecord> records = [];

  Future<void> load() async {
    final loaded = await guard(_repository.getHealthRecords);
    if (loaded != null) records = loaded;
  }

  Future<bool> add(String type, double value, String unit) async {
    final succeeded = await command(
        () => _repository.addHealthRecord(type: type, value: value, unit: unit));
    if (!succeeded) return false;
    await load();
    return true;
  }

  Future<void> delete(String id) async {
    await command(() => _repository.deleteHealthRecord(id));
    await load();
  }

  Future<bool> setConnection(bool enabled) =>
      command(() => _repository.setHealthConnectEnabled(enabled));
}
