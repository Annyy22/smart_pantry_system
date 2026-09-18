import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:smart_pantry_system/data/models/models.dart';
import 'package:smart_pantry_system/data/repositories/smart_pantry_repository.dart';
import 'package:smart_pantry_system/viewmodels/viewmodels.dart';
import 'package:smart_pantry_system/views/profile/me_screen.dart';

void main() {
  testWidgets(
    'Empty library tabs keep a working portrait add tile on a small screen',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final client = SupabaseClient('https://example.supabase.co', 'test-key');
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
      await tester.runAsync(client.dispose);
    },
  );
}
