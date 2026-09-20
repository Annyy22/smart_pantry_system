import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:smart_pantry_system/data/models/models.dart';
import 'package:smart_pantry_system/data/repositories/smart_pantry_repository.dart';
import 'package:smart_pantry_system/viewmodels/viewmodels.dart';
import 'package:smart_pantry_system/views/shopping/shopping_screen.dart';

class ShoppingReviewRepository extends SmartPantryRepository {
  ShoppingReviewRepository(super.client);

  List<ShoppingItem> shopping = [
    ShoppingItem(
      id: 'milk',
      name: 'Milk',
      quantity: 1,
      unit: 'L',
      isPurchased: true,
      purchasedAt: DateTime(2026, 9, 20, 10, 30),
    ),
    ShoppingItem(
      id: 'eggs',
      name: 'Eggs',
      quantity: 12,
      unit: 'piece',
      isPurchased: true,
      purchasedAt: DateTime(2026, 9, 20, 11, 15),
    ),
  ];
  final List<PantryItem> addedPantryItems = [];

  @override
  Future<List<ShoppingItem>> getShoppingItems() async =>
      List<ShoppingItem>.from(shopping);

  @override
  Future<List<PantryItem>> getPantryItems() async =>
      List<PantryItem>.from(addedPantryItems);

  @override
  Future<void> addPantryItem(PantryItem item) async {
    addedPantryItems.add(item);
  }

  @override
  Future<void> deleteShoppingItems(List<String> ids) async {
    shopping.removeWhere((item) => ids.contains(item.id));
  }

  @override
  Future<List<Recipe>> getRecipes() async => [];
}

void main() {
  late SupabaseClient client;

  setUpAll(() {
    client = SupabaseClient('https://example.supabase.co', 'test-key');
  });

  tearDownAll(() async {
    await client.dispose();
  });

  testWidgets(
    'Any purchased pantry button reviews all items in one date-time flow',
    (tester) async {
      final repository = ShoppingReviewRepository(client);
      final shopping = ShoppingViewModel(repository)
        ..items = List<ShoppingItem>.from(repository.shopping);
      final pantry = PantryViewModel(repository);
      final recipes = RecipeViewModel(repository);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: shopping),
            ChangeNotifierProvider.value(value: pantry),
            ChangeNotifierProvider.value(value: recipes),
          ],
          child: const MaterialApp(
            home: Scaffold(body: ShoppingScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.move_to_inbox_outlined), findsNWidgets(2));

      // Tapping either purchased row opens the same review list.
      await tester.tap(find.byIcon(Icons.move_to_inbox_outlined).last);
      await tester.pumpAndSettle();

      expect(find.text('Review pantry items'), findsOneWidget);
      expect(find.text('Milk'), findsWidgets);
      expect(find.text('Eggs'), findsWidgets);
      expect(find.text('Use current'), findsNothing);
      expect(find.text('Change date/time'), findsNothing);
      expect(find.text('Add all 2 to Pantry'), findsOneWidget);

      // Date and time are edited together in one interface.
      await tester.tap(find.text('Change').first);
      await tester.pumpAndSettle();
      expect(find.byType(CalendarDatePicker), findsOneWidget);
      expect(find.text('Hour'), findsOneWidget);
      expect(find.text('Minute'), findsOneWidget);
      expect(find.text('Save date & time'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Add all 2 to Pantry'));
      await tester.pumpAndSettle();

      expect(repository.addedPantryItems, hasLength(2));
      expect(repository.shopping, isEmpty);
      expect(
        repository.addedPantryItems.every(
          (item) =>
              item.source == 'shopping_list' && item.purchaseDate != null,
        ),
        isTrue,
      );
      expect(find.text('Review pantry items'), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      shopping.dispose();
      pantry.dispose();
      recipes.dispose();
    },
  );
}
