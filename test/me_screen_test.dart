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
              create: (_) => RecentRecipeHistoryViewModel(repository),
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
      await tester.tap(
      find.descendant(
        of: find.byType(TabBar),
        matching: find.text('Saved'),
      ),
    );
      await tester.pumpAndSettle();
      expect(find.text('Your saved recipes'), findsOneWidget);
      await tester.tap(
      find.descendant(
        of: find.byType(TabBar),
        matching: find.text('Cooked'),
      ),
    );
      await tester.pumpAndSettle();
      expect(find.text('Cook something new'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
      'Liked saved and history stay newest-first with add tile at the back',
      (tester) async {
    final repo = SmartPantryRepository(client);
    final recipes = RecipeViewModel(repo)
      ..recipes = List.generate(
        6,
        (i) => Recipe.fromJson({
          'id': '$i',
          'title': 'Dish $i',
          'instructions': ['Cook'],
        }),
      );
    final library = RecipeLibraryViewModel(repo);
    for (var i = 0; i < 6; i++) {
      library.likedRecipeIds.add('$i');
      library.actionTimes['$i'] = DateTime(2026, 9, i + 1);
    }
    library.savedRecipeIds
      ..add('1')
      ..add('4');

    final recentHistory = RecentRecipeHistoryViewModel(repo)
      ..entries = [
        RecipeViewHistoryEntry(
          recipeId: '4',
          recipeTitle: 'Recently viewed',
          viewedAt: DateTime(2026, 9, 20, 12),
        ),
      ];

    final history = CookingHistoryViewModel(repo)
      ..entries = [
        CookingHistoryEntry(
          id: 'old',
          recipeId: '1',
          recipeTitle: 'Older meal',
          selectedServings: 1,
          status: 'confirmed',
          confirmedAt: DateTime(2026, 9, 1),
        ),
        CookingHistoryEntry(
          id: 'new',
          recipeId: '4',
          recipeTitle: 'Newest meal',
          selectedServings: 2,
          status: 'confirmed',
          confirmedAt: DateTime(2026, 9, 20),
        ),
      ];

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => ProfileViewModel(repo)
              ..profile = const Profile(id: 'test', displayName: 'Cook'),
          ),
          ChangeNotifierProvider.value(value: recipes),
          ChangeNotifierProvider.value(value: library),
          ChangeNotifierProvider.value(value: recentHistory),
          ChangeNotifierProvider.value(value: history),
        ],
        child: MaterialApp(
          home: Scaffold(body: MeScreen(onBrowseRecipes: () {})),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Six liked recipes: latest is first and the add tile is hidden (> 5).
    expect(find.byIcon(Icons.add_circle_outline), findsNothing);
    expect(
      tester.getTopLeft(find.text('Dish 5')).dy,
      lessThanOrEqualTo(tester.getTopLeft(find.text('Dish 4')).dy),
    );
    expect(
      tester.getTopLeft(find.text('Dish 5')).dx,
      lessThan(tester.getTopLeft(find.text('Dish 4')).dx),
    );

    // Five liked recipes: the add tile returns at the end of the grid.
    library.likedRecipeIds.remove('0');
    library.notifyListeners();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byIcon(Icons.add_circle_outline),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.byIcon(Icons.add_circle_outline), findsOneWidget);

    // Saved recipes also use latest activity first and keep + after recipes.
    await tester.tap(
      find.descendant(
        of: find.byType(TabBar),
        matching: find.text('Saved'),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Dish 4')).dy,
      lessThanOrEqualTo(tester.getTopLeft(find.text('Dish 1')).dy),
    );
    expect(
      find.byKey(const ValueKey<String>('me-saved-grid-add')),
      findsOneWidget,
    );

    // Recent history exposes only the supported 7/14/30-day filters.
    await tester.tap(
      find.descendant(
        of: find.byType(TabBar),
        matching: find.text('Recent'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Recently viewed'), findsWidgets);
    expect(find.text('7 days'), findsOneWidget);
    expect(find.text('14 days'), findsOneWidget);
    expect(find.text('30 days'), findsOneWidget);

    // Cooked history is explicitly sorted by confirmed time, newest first.
    await tester.tap(
      find.descendant(
        of: find.byType(TabBar),
        matching: find.text('Cooked'),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Newest meal')).dy,
      lessThanOrEqualTo(tester.getTopLeft(find.text('Older meal')).dy),
    );
    expect(
      find.byKey(const ValueKey<String>('me-history-add')),
      findsOneWidget,
    );

    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    library.dispose();
    recipes.dispose();
    recentHistory.dispose();
    history.dispose();
  });

}
