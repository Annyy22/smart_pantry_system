import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/models.dart';

class LocalDbService {
  static Database? _database;
  final Map<String, PantryItem> _webPantryItems = {};

  bool get _isSupportedPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  Future<Database?> get database async {
    if (!_isSupportedPlatform) return null;
    if (_database != null && _database!.isOpen) return _database!;
    try {
      _database = await _initDb();
      return _database;
    } catch (e) {
      debugPrint('LocalDbService init error: $e');
      return null;
    }
  }

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'smart_pantry.db');

    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE pantry_items (
            id TEXT PRIMARY KEY,
            name TEXT,
            quantity REAL,
            unit TEXT,
            category TEXT,
            expiry_date TEXT,
            purchase_date TEXT,
            is_low_stock INTEGER
          )
        ''');
        await db.execute('''
          CREATE TABLE recipes (
            id TEXT PRIMARY KEY,
            title TEXT,
            description TEXT,
            meal_type TEXT,
            difficulty TEXT,
            prep_time INTEGER,
            cook_time INTEGER
          )
        ''');
      },
    );
  }

  Future<void> savePantryItems(List<PantryItem> items) async {
    if (kIsWeb || !_isSupportedPlatform) {
      _webPantryItems
        ..clear()
        ..addEntries(items.map((item) => MapEntry(item.id, item)));
      return;
    }
    final db = await database;
    if (db == null) return;
    try {
      await db.transaction((txn) async {
        await txn.delete('pantry_items');
        for (final item in items) {
          await txn.insert('pantry_items', _toLocalMap(item));
        }
      });
    } catch (e) {
      debugPrint('savePantryItems error: $e');
    }
  }

  Future<void> upsertPantryItem(PantryItem item) async {
    if (kIsWeb || !_isSupportedPlatform) {
      _webPantryItems[item.id] = item;
      return;
    }
    final db = await database;
    if (db == null) return;
    try {
      await db.insert(
        'pantry_items',
        _toLocalMap(item),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      debugPrint('upsertPantryItem error: $e');
    }
  }

  Future<void> deletePantryItem(String id) async {
    if (kIsWeb || !_isSupportedPlatform) {
      _webPantryItems.remove(id);
      return;
    }
    final db = await database;
    if (db == null) return;
    try {
      await db.delete('pantry_items', where: 'id = ?', whereArgs: [id]);
    } catch (e) {
      debugPrint('deletePantryItem error: $e');
    }
  }

  Map<String, dynamic> _toLocalMap(PantryItem item) => {
    'id': item.id,
    'name': item.name,
    'quantity': item.quantity,
    'unit': item.unit,
    'category': item.category,
    'expiry_date': item.expiryDate?.toIso8601String(),
    'purchase_date': item.purchaseDate?.toIso8601String(),
    'is_low_stock': item.isLowStock ? 1 : 0,
  };

  Future<List<PantryItem>> getPantryItems() async {
    if (kIsWeb || !_isSupportedPlatform) return _webPantryItems.values.toList();
    final db = await database;
    if (db == null) return _webPantryItems.values.toList();
    try {
      final List<Map<String, dynamic>> maps = await db.query('pantry_items');
      return maps.map((map) {
        return PantryItem(
          id: map['id']?.toString() ?? '',
          name: map['name']?.toString() ?? '',
          quantity: (map['quantity'] as num?)?.toDouble() ?? 0.0,
          unit: map['unit']?.toString() ?? '',
          category: map['category']?.toString() ?? 'other',
          expiryDate: map['expiry_date'] != null
              ? DateTime.tryParse(map['expiry_date'].toString())
              : null,
          purchaseDate: map['purchase_date'] != null
              ? DateTime.tryParse(map['purchase_date'].toString())
              : null,
          isLowStock: map['is_low_stock'] == 1,
        );
      }).toList();
    } catch (e) {
      debugPrint('getPantryItems local error: $e');
      return [];
    }
  }
}
