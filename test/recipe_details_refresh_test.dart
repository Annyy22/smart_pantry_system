import 'package:flutter/material.dart';
import 'package:smart_pantry_system/views/pantry/pantry_screen.dart';
import 'package:smart_pantry_system/views/home/home_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:smart_pantry_system/data/models/models.dart';
import 'package:smart_pantry_system/data/repositories/smart_pantry_repository.dart';
import 'package:smart_pantry_system/viewmodels/viewmodels.dart';
import 'package:smart_pantry_system/views/recipes/recipe_detail_screen.dart';

final sample = Recipe.fromJson({
  'id': 'recipe-1',
  'title': 'Tomato and eggs',
  'dataset_source': 'howtocook',
  'ingredients': ['Tomatoes', 'Eggs'],
  'instructions': ['Cut tomatoes.', 'Fry the eggs.'],
  'nutritional_info': {
    'source_text': '## Quantities\n2 eggs\n## Instructions\nFry the eggs.'
  },
});

class FakeRepository extends SmartPantryRepository {
  FakeRepository(super.client);
  bool fail = false;
  int likes = 0;
  int pantryLoads = 0;
  List<PantryItem> pantry = [];
  @override
  Future<List<Recipe>> getRecipes() async => List.generate(
      8,
      (i) => Recipe.fromJson({
            'id': '$i',
            'title': 'Dish $i',
            'dataset_source': 'howtocook',
            'instructions': ['Cook'],
          }));
  @override
  Future<Profile> getProfile() async => const Profile(id: 'user');
  @override
  Future<List<PantryItem>> getPantryItems() async {
    pantryLoads++;
    return pantry;
  }

  @override
  Future<List<HealthRecord>> getHealthRecords() async => [];
  @override
  Future<List<ShoppingItem>> getShoppingItems() async => [];
  @override
  Future<WeatherSnapshot?> refreshWeather() async => null;
  @override
  Future<void> saveRecommendationInsights(
      Map<String, RecommendationInsight> values) async {}

  @override
  Future<Recipe> getRecipeById(String id) async {
    if (fail) throw Exception('offline');
    return sample;
  }

  @override
  Future<void> setRecipeAction(String id, {bool? liked, bool? saved}) async {
    likes++;
  }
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
      'Details render, double tap likes once, failed refresh offers retry',
      (tester) async {
    final repository = FakeRepository(client)..fail = true;
    final library = RecipeLibraryViewModel(repository);
    await tester.pumpWidget(MultiProvider(providers: [
      ChangeNotifierProvider(create: (_) => RecipeViewModel(repository)),
      ChangeNotifierProvider.value(value: library),
      ChangeNotifierProvider(create: (_) => PantryViewModel(repository)),
      ChangeNotifierProvider(create: (_) => ShoppingViewModel(repository)),
      ChangeNotifierProvider(
          create: (_) => CookingHistoryViewModel(repository)),
    ], child: MaterialApp(home: RecipeDetailScreen(recipe: sample))));
    await tester.pumpAndSettle(const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate, const Duration(seconds: 5));
    expect(find.text('Tomato and eggs'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    repository.fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsNothing);
    final image = find.byKey(const ValueKey('recipe-detail-hero'));
    expect(image, findsOneWidget);
    await tester.tap(image);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(image);
    await tester.pumpAndSettle();
    expect(library.isLiked(sample.id), isTrue);
    expect(repository.likes, 1);
    await tester.tap(image);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(image);
    await tester.pumpAndSettle();
    expect(repository.likes, 1);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    library.dispose();
  });
  testWidgets(
      'Pull refresh works in empty and short pantry and rotates Home suggestions',
      (tester) async {
    final repo = FakeRepository(client);
    final recipes = RecipeViewModel(repo);
    final pantry = PantryViewModel(repo);
    await recipes.refreshRecommendations(refreshCatalogue: true);
    final before = recipes.homeRecommendations.map((r) => r.id).toList();
    Widget page(Widget child) => MultiProvider(providers: [
          ChangeNotifierProvider.value(value: recipes),
          ChangeNotifierProvider.value(value: pantry),
          ChangeNotifierProvider(create: (_) => ShoppingViewModel(repo)),
          ChangeNotifierProvider(create: (_) => HealthViewModel(repo)),
          ChangeNotifierProvider(create: (_) => ProfileViewModel(repo)),
        ], child: MaterialApp(home: Scaffold(body: child)));
    await tester.pumpWidget(page(const PantryScreen()));
    await tester.pumpAndSettle();
    var loads = repo.pantryLoads;
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 350));
    await tester.pumpAndSettle();
    expect(repo.pantryLoads, greaterThan(loads));
    expect(
        recipes.homeRecommendations.map((r) => r.id).toList(), isNot(before));
    repo.pantry = [
      PantryItem(
          id: 'egg',
          name: 'Egg',
          quantity: 1,
          unit: 'piece',
          purchaseDate: DateTime.now())
    ];
    await pantry.load();
    await tester.pumpAndSettle();
    loads = repo.pantryLoads;
    await tester.drag(find.byType(ListView), const Offset(0, 350));
    await tester.pumpAndSettle();
    expect(repo.pantryLoads, greaterThan(loads));
    await tester.pumpWidget(page(HomeScreen(onNavigate: (_) {})));
    await tester.pumpAndSettle();
    final homeBefore = recipes.homeRecommendations.map((r) => r.id).toList();
    await tester.drag(find.byType(ListView).first, const Offset(0, 350));
    await tester.pumpAndSettle();
    expect(recipes.homeRecommendations.map((r) => r.id).toList(),
        isNot(homeBefore));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    recipes.dispose();
    pantry.dispose();
  });
}
