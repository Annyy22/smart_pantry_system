import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:smart_pantry_system/data/models/models.dart';
import 'package:smart_pantry_system/data/repositories/smart_pantry_repository.dart';
import 'package:smart_pantry_system/viewmodels/viewmodels.dart';
import 'package:smart_pantry_system/views/profile/me_screen.dart';

void main() {
  late SupabaseClient client;
  setUpAll(() {
    client = SupabaseClient('https://example.supabase.co', 'test-key');
  });
  tearDownAll(() async {
    await client.dispose();
  });
  testWidgets(
    'Empty library tabs keep a working portrait add tile on a small screen',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repository = SmartPantryRepository(client);
      var opened = 0;
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(
              create: (_) => ProfileViewModel(repository)
                ..profile = const Profile(id: 'test', displayName: 'Home Cook'),
            ),
            ChangeNotifierProvider(create: (_) => RecipeViewModel(repository)),
            ChangeNotifierProvider(
              create: (_) => RecipeLibraryViewModel(repository),
            ),
            ChangeNotifierProvider(
              create: (_) => CookingHistoryViewModel(repository),
            ),
          ],
          child: MaterialApp(
            home: Scaffold(body: MeScreen(onBrowseRecipes: () => opened++)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Your liked recipes'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.add_circle_outline).first);
      expect(opened, 1);
      await tester.tap(find.text('Saved').last);
      await tester.pumpAndSettle();
      expect(find.text('Your saved recipes'), findsOneWidget);
      await tester.tap(find.text('History'));
      await tester.pumpAndSettle();
      expect(find.text('Cook something new'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets('Newest liked recipe appears first and add tile hides above five',
      (tester) async {
    final repo = SmartPantryRepository(client);
    final recipes = RecipeViewModel(repo)
      ..recipes = List.generate(
          6,
          (i) => Recipe.fromJson({
                'id': '$i',
                'title': 'Dish $i',
                'instructions': ['Cook'],
              }));
    final library = RecipeLibraryViewModel(repo);
    for (var i = 0; i < 6; i++) {
      library.likedRecipeIds.add('$i');
      library.actionTimes['$i'] = DateTime(2026, 9, i + 1);
    }
    await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider(
              create: (_) => ProfileViewModel(repo)
                ..profile = const Profile(id: 'test', displayName: 'Cook')),
          ChangeNotifierProvider.value(value: recipes),
          ChangeNotifierProvider.value(value: library),
          ChangeNotifierProvider(create: (_) => CookingHistoryViewModel(repo)),
        ],
        child: MaterialApp(
            home: Scaffold(body: MeScreen(onBrowseRecipes: () {})))));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.add_circle_outline), findsNothing);
    expect(tester.getTopLeft(find.text('Dish 5')).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.text('Dish 4')).dy));
    expect(tester.getTopLeft(find.text('Dish 5')).dx,
        lessThan(tester.getTopLeft(find.text('Dish 4')).dx));
    library.likedRecipeIds.remove('0');
    library.notifyListeners();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byIcon(Icons.add_circle_outline), 250,
        scrollable: find.byType(Scrollable).last);
    expect(find.byIcon(Icons.add_circle_outline), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    library.dispose();
    recipes.dispose();
  });
}
