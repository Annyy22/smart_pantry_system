import 'package:flutter_test/flutter_test.dart';
import 'package:smart_pantry_system/core/services/culinary_tutorial_director.dart';
import 'package:smart_pantry_system/data/models/models.dart';
import 'package:smart_pantry_system/views/recipes/cooking_guide_screen.dart';

void main() {
  const recipe = Recipe(
    id: 'recipe-1',
    title: 'Braised Tofu',
    description: 'Tofu braised in a savoury sauce.',
    instructions: ['Pan-fry tofu until golden.', 'Add sauce and simmer.'],
    ingredients: [
      RecipeIngredient(name: 'Tofu', quantity: 300, unit: 'g'),
      RecipeIngredient(name: 'Soy sauce', quantity: 2, unit: 'tbsp'),
    ],
  );

  group('CulinaryTutorialDirector', () {
    test('prioritises the real cooking technique over the generic add verb', () {
      final plan = CulinaryTutorialDirector.plan(
        recipe: recipe,
        stepIndex: 0,
        instruction: 'Add tofu to the pan and fry until golden on both sides.',
        ingredients: const [
          RecipeIngredient(name: 'Tofu', quantity: 300, unit: 'g'),
        ],
      );

      expect(plan.action, CookingAction.fry);
      expect(plan.technique, contains('FRYING'));
      expect(plan.tools, contains('Frying pan or wok'));
      expect(plan.completionCue, contains('golden-brown'));
      expect(plan.visualDirection, contains('Braised Tofu'));
      expect(plan.visualDirection, contains('tofu'));
    });

    test('directs pounding to a mortar and pestle scene', () {
      final plan = CulinaryTutorialDirector.plan(
        recipe: recipe,
        stepIndex: 1,
        instruction: 'Pound garlic and chillies into a coarse paste.',
        ingredients: const [
          RecipeIngredient(name: 'Garlic', quantity: 3, unit: 'cloves'),
          RecipeIngredient(name: 'Chilli', quantity: 2, unit: 'pcs'),
        ],
      );

      expect(plan.action, CookingAction.pound);
      expect(plan.tools, contains('Mortar and pestle'));
      expect(plan.visualDirection, contains('pounded inside a mortar'));
      expect(plan.completionCue, contains('texture'));
    });

    test('does not invent ingredient names when none are matched', () {
      final plan = CulinaryTutorialDirector.plan(
        recipe: recipe,
        stepIndex: 0,
        instruction: 'Cook until the mixture thickens.',
        ingredients: const [],
      );

      expect(plan.ingredients, isEmpty);
      expect(plan.visualDirection, contains('do not invent ingredients'));
    });
  });
}
