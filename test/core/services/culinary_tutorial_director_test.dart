import 'package:flutter_test/flutter_test.dart';
import 'package:smart_pantry_system/core/services/culinary_tutorial_director.dart';
import 'package:smart_pantry_system/data/models/models.dart';
import 'package:smart_pantry_system/core/services/cooking_action.dart';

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
      expect(plan.howTo, contains('braised dish'));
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


    test('builds distinct whole-recipe profiles instead of one shared flow', () {
      const friedRice = Recipe(
        id: 'fried-rice',
        title: 'Egg Fried Rice',
        description: 'Rice stir-fried with egg.',
        instructions: [
          'Scramble the egg in a hot wok.',
          'Add rice and stir-fry until the grains separate.',
          'Season and toss to combine.',
        ],
        ingredients: [
          RecipeIngredient(name: 'Rice', quantity: 2, unit: 'cups'),
          RecipeIngredient(name: 'Egg', quantity: 2, unit: 'pcs'),
        ],
      );
      const steamedEgg = Recipe(
        id: 'steamed-egg',
        title: 'Chinese Steamed Egg',
        description: 'Silky steamed egg custard.',
        instructions: [
          'Beat eggs with warm water and strain.',
          'Steam gently until just set.',
        ],
        ingredients: [
          RecipeIngredient(name: 'Egg', quantity: 2, unit: 'pcs'),
          RecipeIngredient(name: 'Water', quantity: 1, unit: 'cup'),
        ],
      );

      final friedProfile = CulinaryRecipeProfile.analyse(friedRice);
      final steamedProfile = CulinaryRecipeProfile.analyse(steamedEgg);
      final steamPlan = CulinaryTutorialDirector.plan(
        recipe: steamedEgg,
        stepIndex: 1,
        instruction: steamedEgg.instructions[1],
        ingredients: steamedEgg.ingredients,
      );

      expect(friedProfile.method, RecipeCookingMethod.stirFry);
      expect(friedProfile.workflow, contains(CookingAction.fry));
      expect(steamedProfile.method, RecipeCookingMethod.steam);
      expect(steamPlan.action, CookingAction.steam);
      expect(steamPlan.foodState, 'steaming');
      expect(steamPlan.howTo, contains('steady steam'));
      expect(steamPlan.visualDirection, contains('WHOLE-RECIPE METHOD: STEAMING'));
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
